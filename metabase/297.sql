WITH RemarksAggregation AS (
  SELECT inv_ln.id AS line_id, STRING_AGG(status.rmk, ', ') AS Remarks
  FROM invoice_line_ters inv_ln
  LEFT JOIN invoice_status_audit_ters status ON status.inv_id = inv_ln.inv_id
  WHERE inv_ln.is_act = true
  GROUP BY inv_ln.id
),
InvoiceImageURLAggregation AS (
  SELECT inv.id AS inv_id, 
--   STRING_AGG(iat.inv_url, ', ') AS Invoice_Image_URL
  CONCAT('https://d2f6z7sdtkfhb8.cloudfront.net/', iat.inv_url, '?Policy=eyJTdGF0ZW1lbnQiOlt7IlJlc291cmNlIjoiaHR0cHM6Ly9kMmY2ejdzZHRrZmhiOC5jbG91ZGZyb250Lm5ldC9pbnZvaWNlcy8yMDIzLzQvMTY4MjUxNDkwODk1Ni1zdGFydHNfOTQ1LnBuZyIsIkNvbmRpdGlvbiI6eyJEYXRlTGVzc1RoYW4iOnsiQVdTOkVwb2NoVGltZSI6MTY5NzYyOTUxNH19fV19&Signature=ZalEQ8UcEPfUUesbijhkzEtY779yikhZx6I5ldIjEVlFqjiKxf3VdnNmdFPYNEcOnhOY-8qTt2I92JKiDM4S7cJsrOP7VVw7qQIQp37hxL1cOlU0WJeGvtfhhkZnHZ44aFm0znsipOrznkbvn~uKmABiDNI4aI250t4OV-8KkPMqrMuxxQ~NMFMQEM1PWnG4i4vYJQV4vGQnGq1pl1fAHjIotRDdGz31jequttrKacXL0ora2Ef6CYnGiOLKEe5voMQ5BOAdk4FunziFlczGyeTt2gal322L3NYwUtA90TKhbKSv9NTEiA~fVoK6ZdGeZIQNEWUXw7yfftgQgWnjwQ__&Key-Pair-Id=AKIA4MKWN7QTHTPO7J65')
  AS Invoice_Image_URL
  FROM invoice_ters inv
  LEFT JOIN invoice_attachment_ters iat ON iat.inv_id = inv.id AND iat.is_act = true
  WHERE inv.is_act = true
  GROUP BY inv.id, iat.inv_url
),
CaseIdAggregation AS (
  SELECT inv_ln.id AS line_id, STRING_AGG(rfi.case_id, ', ') AS Case_Id, STRING_AGG(rfi.ser_no, ', ') AS Serial_Number
  FROM invoice_line_ters inv_ln
  LEFT JOIN rfis rfi ON inv_ln.id = rfi.inv_line_id AND rfi.is_act = true
  WHERE inv_ln.is_act = true
  GROUP BY inv_ln.id
),
SerialNumberAggregation AS (
  SELECT inv_ln.id AS line_id, STRING_AGG(rfi.ser_no, ', ') AS Serial_Number
  FROM invoice_line_ters inv_ln
  LEFT JOIN rfis rfi ON inv_ln.id = rfi.inv_line_id AND rfi.is_act = true
  WHERE inv_ln.is_act = true
  GROUP BY inv_ln.id
),
--  STATUS MAPPING CTE
StatusMapping AS (
  SELECT 3 AS st_val, 'WAITING' AS st_name UNION ALL
  SELECT 6, 'CANCELLED' UNION ALL
  SELECT 1000, 'INFORMATION_PROVIDED' UNION ALL
  SELECT 123530001, 'REGISTERED' UNION ALL
  SELECT 123530002, 'ALLOCATED' UNION ALL
  SELECT 123530003, 'ASSIGNED' UNION ALL
  SELECT 123530004, 'REJECTED' UNION ALL
  SELECT 123530005, 'REOPEN' UNION ALL
  SELECT 123530006, 'SOLVED' UNION ALL
  SELECT 123530007, 'CLOSED' UNION ALL
  SELECT 123530008, 'APPROVED' UNION ALL
  SELECT 123530009, 'RESOLVED' UNION ALL
  SELECT 123530010, 'CLOSED_BY_ENGINEER' UNION ALL
  SELECT 123530011, 'TRANSFERRED'
),
RankedCases AS (
    SELECT
        rfi.inv_id,
        rfi.inv_line_id,
        rfi.ser_no,
        rfi.case_id,
        rfi.status,
        inv.inv_dt,
        ROW_NUMBER() OVER (
            PARTITION BY rfi.ser_no,inv.cre_by
            ORDER BY
                CASE 
                    WHEN rfi.status IN (123530007, 123530010) THEN 1  -- CLOSED / CLOSED_BY_ENGINEER
                    ELSE 2
                END,
                rfi.upd_on DESC
        ) AS rn
    FROM rfis rfi
    JOIN invoice_ters inv ON inv.id = rfi.inv_id
    WHERE rfi.is_act = true
	AND rfi.status IS NOT NULL  
)




select "Item Type","Item name","ISP Code","ISP Name","ISP Department","Retailer Name","Retailer Code","Customer Name",
"Customer Mobile","Invoice Number","Invoice Url","Invoice Date","Remarks","Creation Date","Item Code","Item Name","Serial Numbers",
"Case Id","Case Status",
case when coalesce("Serial Numbers",'')!='' then round(("Price"/"Quantity")::numeric) else "Price" end "Price",
case when coalesce("Serial Numbers",'')!='' then round(("Quantity"/"Quantity")::numeric) else 
"Quantity" end "Quantity","Day","Month","Year", "Invoice status",
   "ASM Code",
   "ASM Name",
   "RM Code",
   "RM Name",
   "Invoice Retailer Name",
   "Invoice Retailer Code"  from (
SELECT 
  ic.itm_ctgry_nme AS "Item Type",
  i.name AS "Item name",
  isp.emp_cde AS "ISP Code",
  CONCAT(isp.f_name, ' ', isp.l_name) AS "ISP Name",
  isp.dept AS "ISP Department",
  r.name AS "Retailer Name",
  r.code AS "Retailer Code",
  CONCAT(inv.cust_fname, ' ', inv.cust_lname) AS "Customer Name",
  inv.cust_mobile AS "Customer Mobile",
  inv.inv_no AS "Invoice Number",
  STRING_AGG(iiua.Invoice_Image_URL, ', ') AS "Invoice Url",
  DATE(inv.inv_dt) AS "Invoice Date",
  rai.Remarks AS "Remarks",
--   DATE(inv.cre_on) AS "Creation Date",
CASE 
    WHEN inv.cre_on IS NOT NULL 
         AND DATE_TRUNC('month', inv.cre_on) <> DATE_TRUNC('month', data.cre_on)
    THEN DATE(data.cre_on)
    ELSE DATE(inv.cre_on)
END AS "Creation Date",

  i.code AS "Item Code",
  i.name AS "Item Name",
  rc.ser_no AS "Serial Numbers",
  rc.case_id AS "Case Id",
  
    -- Add CASE STATUS HERE
  sm.st_name AS "Case Status",
  
  inv_ln.amt AS "Price",
  inv_ln.qty AS "Quantity",
  TO_CHAR(inv.inv_dt, 'dd') AS "Day",
  TO_CHAR(inv.inv_dt, 'Month') AS "Month",
  DATE_PART('year', inv.inv_dt)::text AS "Year",
  CASE
    WHEN inv.inv_stat = 'SUB' THEN 'Submitted'
    WHEN inv.inv_stat = 'REJ' THEN 'Rejected'
    WHEN inv.inv_stat = 'ACC' THEN 'Accepted'
    WHEN inv.inv_stat = 'INP' THEN 'InProcess'
    WHEN inv.inv_stat = 'SAL' THEN 'Sales'
    WHEN inv.inv_stat = 'RET' THEN 'Return'
  END AS "Invoice status",
  e.emp_cde AS "ASM Code",
  CONCAT(e.f_name, ' ', e.l_name) AS "ASM Name",
  rm.emp_cde AS "RM Code",
  CONCAT(rm.f_name, ' ', rm.l_name) AS "RM Name",
  rt.name AS "Invoice Retailer Name",
  rt.code AS "Invoice Retailer Code"
FROM invoice_ters inv
LEFT JOIN employee isp ON isp.id = inv.cre_by AND isp.role_id = 10
LEFT JOIN rtlr r ON isp.id = r.isp_id
LEFT JOIN rtlr rt ON inv.ret_id = rt.id
LEFT JOIN invoice_line_ters inv_ln ON inv_ln.inv_id = inv.id AND inv_ln.is_act = true
LEFT JOIN items i ON i.id = inv_ln.item_id
LEFT JOIN itm_ctgry ic ON ic.id = i.sb_ctgry
LEFT JOIN RemarksAggregation AS rai ON inv_ln.id = rai.line_id
LEFT JOIN CaseIdAggregation AS ci ON inv_ln.id = ci.line_id
LEFT JOIN InvoiceImageURLAggregation AS iiua ON inv.id = iiua.inv_id

LEFT JOIN ( SELECT cre_on, inv_id FROM invoice_status_audit_ters where inv_stat = 'DRF' ) as data on data.inv_id = inv.id


LEFT JOIN employee e ON e.id = COALESCE(isp.sprvsr_id, isp.sprvsr1, isp.sprvsr2)
LEFT JOIN employee rm ON rm.id = isp.gl_isp_rm
LEFT JOIN employee hod ON hod.id = COALESCE(rm.sprvsr_id, rm.sprvsr1, rm.sprvsr2)

--RFIS JOIN FOR STATUS
JOIN RankedCases rc 
    ON rc.inv_line_id = inv_ln.id
   AND rc.rn = 1

LEFT JOIN StatusMapping sm 
    ON sm.st_val = rc.status

WHERE inv.cre_by_role = 10 AND inv.is_act = true 
AND isp.emp_cde is not null
-- Add your additional optional filter conditions here

[[AND e.id = {{asm_id}}]]
[[AND rm.id = {{rm_id}}]]
[[AND hod.id = {{hod_id}}]]
-- [[AND EXTRACT(MONTH FROM inv.cre_on) IN (SELECT unnest(string_to_array({{month}}, ',')::int[]))]]
-- [[AND EXTRACT(YEAR FROM inv.cre_on) = {{year}}]]
[[AND isp.emp_dept = {{emp_dept}}]]
[[AND isp.id = {{isp_id}}]]
GROUP BY inv_ln.id, isp.id, r.id, i.id, e.id, inv.id, rm.id, ic.id,  rc.case_id, rc.ser_no ,rai.Remarks, rt.name, rt.code ,data.cre_on,sm.st_name

) as d 
where 1=1 --and "Serial Numbers"='Kbs2509200457' 

[[AND EXTRACT(MONTH FROM "Creation Date") IN (SELECT unnest(string_to_array({{month}}, ',')::int[]))]]
[[AND EXTRACT(YEAR FROM "Creation Date") IN (SELECT unnest(string_to_array({{year}}, ',')::int[]))]]




