DROP TABLE IF EXISTS #belzutifan_prior_treatment_summary;
;WITH idx AS (
    SELECT
        c.PatientDurableKey,
        c.startdatebelzutifan
    FROM #core_data_for_joining c
    WHERE c.startdatebelzutifan IS NOT NULL
),
all_relevant_orders AS (
    SELECT
        i.PatientDurableKey,
        i.startdatebelzutifan,
        CONVERT(date, CONVERT(char(8), mocf.StartDateKey), 112) AS treatment_start_date,
        md.SimpleGenericName,
        md.Name AS MedicationName,
        CASE
            WHEN LOWER(ISNULL(md.SimpleGenericName, '')) LIKE N'%axitinib%' THEN N'axitinib'
            WHEN LOWER(ISNULL(md.SimpleGenericName, '')) LIKE N'%pembrolizumab%' THEN N'pembrolizumab'
            WHEN LOWER(ISNULL(md.SimpleGenericName, '')) LIKE N'%cabozantinib%' THEN N'cabozantinib'
            WHEN LOWER(ISNULL(md.SimpleGenericName, '')) LIKE N'%nivolumab%' THEN N'nivolumab'
            WHEN LOWER(ISNULL(md.SimpleGenericName, '')) LIKE N'%ipilimumab%' THEN N'ipilimumab'
            WHEN LOWER(ISNULL(md.SimpleGenericName, '')) LIKE N'%lenvatinib%' THEN N'lenvatinib'
            WHEN LOWER(ISNULL(md.SimpleGenericName, '')) LIKE N'%avelumab%' THEN N'avelumab'
            WHEN LOWER(ISNULL(md.SimpleGenericName, '')) LIKE N'%everolimus%' THEN N'everolimus'
            WHEN LOWER(ISNULL(md.SimpleGenericName, '')) LIKE N'%erlotinib%' THEN N'erlotinib'
            WHEN LOWER(ISNULL(md.SimpleGenericName, '')) LIKE N'%bevacizumab%' THEN N'bevacizumab'
            WHEN LOWER(ISNULL(md.SimpleGenericName, '')) LIKE N'%pazopanib%' THEN N'pazopanib'
            WHEN LOWER(ISNULL(md.SimpleGenericName, '')) LIKE N'%sunitinib%' THEN N'sunitinib'
            WHEN LOWER(ISNULL(md.SimpleGenericName, '')) LIKE N'%tivozanib%' THEN N'tivozanib'
            WHEN LOWER(ISNULL(md.SimpleGenericName, '')) LIKE N'%belzutifan%' THEN N'belzutifan'
            ELSE NULL
        END AS component_drug
    FROM idx i
    JOIN dbo.MedicationOrderComponentFact mocf
        ON i.PatientDurableKey = mocf.PatientDurableKey
    JOIN dbo.MedicationDim md
        ON mocf.MedicationKey = md.MedicationKey
    WHERE mocf.StartDateKey > 0
      AND mocf._IsDeleted = 0
      AND mocf._IsInferred = 0
      AND mocf.Count = 1
      AND md._IsDeleted = 0
      AND md._IsInferred = 0
      AND CONVERT(date, CONVERT(char(8), mocf.StartDateKey), 112) < i.startdatebelzutifan
      AND (
            LOWER(ISNULL(md.SimpleGenericName, '')) LIKE N'%axitinib%' OR
            LOWER(ISNULL(md.SimpleGenericName, '')) LIKE N'%pembrolizumab%' OR
            LOWER(ISNULL(md.SimpleGenericName, '')) LIKE N'%cabozantinib%' OR
            LOWER(ISNULL(md.SimpleGenericName, '')) LIKE N'%nivolumab%' OR
            LOWER(ISNULL(md.SimpleGenericName, '')) LIKE N'%ipilimumab%' OR
            LOWER(ISNULL(md.SimpleGenericName, '')) LIKE N'%lenvatinib%' OR
            LOWER(ISNULL(md.SimpleGenericName, '')) LIKE N'%avelumab%' OR
            LOWER(ISNULL(md.SimpleGenericName, '')) LIKE N'%everolimus%' OR
            LOWER(ISNULL(md.SimpleGenericName, '')) LIKE N'%erlotinib%' OR
            LOWER(ISNULL(md.SimpleGenericName, '')) LIKE N'%bevacizumab%' OR
            LOWER(ISNULL(md.SimpleGenericName, '')) LIKE N'%pazopanib%' OR
            LOWER(ISNULL(md.SimpleGenericName, '')) LIKE N'%sunitinib%' OR
            LOWER(ISNULL(md.SimpleGenericName, '')) LIKE N'%tivozanib%' OR
            LOWER(ISNULL(md.SimpleGenericName, '')) LIKE N'%belzutifan%'
      )
),
filtered_orders AS (
    SELECT *
    FROM all_relevant_orders
    WHERE component_drug IS NOT NULL
      AND component_drug <> N'belzutifan'
),
drug_first_dates AS (
    SELECT
        PatientDurableKey,
        startdatebelzutifan,
        component_drug,
        MIN(treatment_start_date) AS first_drug_start_date,
        MAX(treatment_start_date) AS last_drug_start_date,
        COUNT(DISTINCT treatment_start_date) AS n_distinct_order_dates
    FROM filtered_orders
    GROUP BY
        PatientDurableKey,
        startdatebelzutifan,
        component_drug
),
combo_candidates AS (
    SELECT
        d1.PatientDurableKey,
        d1.startdatebelzutifan,
        CASE
            WHEN d1.component_drug = N'axitinib'     AND d2.component_drug = N'pembrolizumab' THEN N'axitinib+pembrolizumab'
            WHEN d1.component_drug = N'cabozantinib' AND d2.component_drug = N'nivolumab'     THEN N'cabozantinib+nivolumab'
            WHEN d1.component_drug = N'ipilimumab'   AND d2.component_drug = N'nivolumab'     THEN N'ipilimumab+nivolumab'
            WHEN d1.component_drug = N'lenvatinib'   AND d2.component_drug = N'pembrolizumab' THEN N'lenvatinib+pembrolizumab'
            WHEN d1.component_drug = N'axitinib'     AND d2.component_drug = N'avelumab'      THEN N'axitinib+avelumab'
            WHEN d1.component_drug = N'everolimus'   AND d2.component_drug = N'lenvatinib'    THEN N'everolimus+lenvatinib'
            WHEN d1.component_drug = N'erlotinib'    AND d2.component_drug = N'bevacizumab'   THEN N'erlotinib+bevacizumab'
        END AS treatment_class,
        CASE
            WHEN d1.first_drug_start_date <= d2.first_drug_start_date THEN d1.first_drug_start_date
            ELSE d2.first_drug_start_date
        END AS first_class_start_date,
        CASE
            WHEN d1.last_drug_start_date >= d2.last_drug_start_date THEN d1.last_drug_start_date
            ELSE d2.last_drug_start_date
        END AS last_class_start_date
    FROM drug_first_dates d1
    JOIN drug_first_dates d2
        ON d1.PatientDurableKey = d2.PatientDurableKey
       AND d1.startdatebelzutifan = d2.startdatebelzutifan
       AND d1.component_drug < d2.component_drug
    WHERE ABS(DATEDIFF(day, d1.first_drug_start_date, d2.first_drug_start_date)) <= 30
      AND (
            (d1.component_drug = N'axitinib'   AND d2.component_drug = N'pembrolizumab') OR
            (d1.component_drug = N'cabozantinib' AND d2.component_drug = N'nivolumab') OR
            (d1.component_drug = N'ipilimumab' AND d2.component_drug = N'nivolumab') OR
            (d1.component_drug = N'lenvatinib' AND d2.component_drug = N'pembrolizumab') OR
            (d1.component_drug = N'axitinib'   AND d2.component_drug = N'avelumab') OR
            (d1.component_drug = N'everolimus' AND d2.component_drug = N'lenvatinib') OR
            (d1.component_drug = N'erlotinib'  AND d2.component_drug = N'bevacizumab')
      )
),
combo_component_map AS (
    SELECT N'axitinib+pembrolizumab' AS treatment_class, N'axitinib' AS component_drug
    UNION ALL SELECT N'axitinib+pembrolizumab', N'pembrolizumab'
    UNION ALL SELECT N'cabozantinib+nivolumab', N'cabozantinib'
    UNION ALL SELECT N'cabozantinib+nivolumab', N'nivolumab'
    UNION ALL SELECT N'ipilimumab+nivolumab', N'ipilimumab'
    UNION ALL SELECT N'ipilimumab+nivolumab', N'nivolumab'
    UNION ALL SELECT N'lenvatinib+pembrolizumab', N'lenvatinib'
    UNION ALL SELECT N'lenvatinib+pembrolizumab', N'pembrolizumab'
    UNION ALL SELECT N'axitinib+avelumab', N'axitinib'
    UNION ALL SELECT N'axitinib+avelumab', N'avelumab'
    UNION ALL SELECT N'everolimus+lenvatinib', N'everolimus'
    UNION ALL SELECT N'everolimus+lenvatinib', N'lenvatinib'
    UNION ALL SELECT N'erlotinib+bevacizumab', N'erlotinib'
    UNION ALL SELECT N'erlotinib+bevacizumab', N'bevacizumab'
),
drugs_in_combos AS (
    SELECT DISTINCT
        cc.PatientDurableKey,
        cc.startdatebelzutifan,
        m.component_drug
    FROM combo_candidates cc
    JOIN combo_component_map m
        ON cc.treatment_class = m.treatment_class
),
mono_candidates AS (
    SELECT
        dfd.PatientDurableKey,
        dfd.startdatebelzutifan,
        dfd.component_drug AS treatment_class,
        dfd.first_drug_start_date AS first_class_start_date,
        dfd.last_drug_start_date AS last_class_start_date
    FROM drug_first_dates dfd
    LEFT JOIN drugs_in_combos dic
        ON dfd.PatientDurableKey = dic.PatientDurableKey
       AND dfd.startdatebelzutifan = dic.startdatebelzutifan
       AND dfd.component_drug = dic.component_drug
    WHERE dic.component_drug IS NULL
),
all_lines AS (
    SELECT
        PatientDurableKey,
        startdatebelzutifan,
        treatment_class,
        first_class_start_date,
        last_class_start_date,
        DATEDIFF(day, first_class_start_date, last_class_start_date) AS class_duration_days
    FROM combo_candidates
    WHERE treatment_class IS NOT NULL
    UNION ALL
    SELECT
        PatientDurableKey,
        startdatebelzutifan,
        treatment_class,
        first_class_start_date,
        last_class_start_date,
        DATEDIFF(day, first_class_start_date, last_class_start_date) AS class_duration_days
    FROM mono_candidates
),
class_ordered AS (
    SELECT
        al.*,
        ROW_NUMBER() OVER (
            PARTITION BY al.PatientDurableKey, al.startdatebelzutifan
            ORDER BY al.first_class_start_date, al.treatment_class
        ) AS line_number
    FROM all_lines al
),
patient_rollup AS (
    SELECT
        i.PatientDurableKey,
        i.startdatebelzutifan,
        MAX(CASE WHEN co.treatment_class = N'axitinib+pembrolizumab' THEN 1 ELSE 0 END) AS had_axitinib_pembrolizumab_prior,
        MAX(CASE WHEN co.treatment_class = N'cabozantinib+nivolumab' THEN 1 ELSE 0 END) AS had_cabozantinib_nivolumab_prior,
        MAX(CASE WHEN co.treatment_class = N'ipilimumab+nivolumab' THEN 1 ELSE 0 END) AS had_ipilimumab_nivolumab_prior,
        MAX(CASE WHEN co.treatment_class = N'lenvatinib+pembrolizumab' THEN 1 ELSE 0 END) AS had_lenvatinib_pembrolizumab_prior,
        MAX(CASE WHEN co.treatment_class = N'axitinib+avelumab' THEN 1 ELSE 0 END) AS had_axitinib_avelumab_prior,
        MAX(CASE WHEN co.treatment_class = N'everolimus+lenvatinib' THEN 1 ELSE 0 END) AS had_everolimus_lenvatinib_prior,
        MAX(CASE WHEN co.treatment_class = N'erlotinib+bevacizumab' THEN 1 ELSE 0 END) AS had_erlotinib_bevacizumab_prior,
        MAX(CASE WHEN co.treatment_class = N'cabozantinib' THEN 1 ELSE 0 END) AS had_cabozantinib_prior,
        MAX(CASE WHEN co.treatment_class = N'pazopanib' THEN 1 ELSE 0 END) AS had_pazopanib_prior,
        MAX(CASE WHEN co.treatment_class = N'sunitinib' THEN 1 ELSE 0 END) AS had_sunitinib_prior,
        MAX(CASE WHEN co.treatment_class = N'axitinib' THEN 1 ELSE 0 END) AS had_axitinib_prior,
        MAX(CASE WHEN co.treatment_class = N'tivozanib' THEN 1 ELSE 0 END) AS had_tivozanib_prior,
        MAX(CASE WHEN co.treatment_class = N'nivolumab' THEN 1 ELSE 0 END) AS had_nivolumab_prior,
        MIN(co.first_class_start_date) AS first_any_prior_treatment_date,
        MAX(co.last_class_start_date) AS last_any_prior_treatment_date,
        COUNT(DISTINCT co.treatment_class) AS n_prior_treatment_classes,
        DATEDIFF(day, MIN(co.first_class_start_date), i.startdatebelzutifan) AS days_first_treatment_to_belzutifan
    FROM idx i
    LEFT JOIN class_ordered co
        ON i.PatientDurableKey = co.PatientDurableKey
       AND i.startdatebelzutifan = co.startdatebelzutifan
    GROUP BY
        i.PatientDurableKey,
        i.startdatebelzutifan
),
line_pivot AS (
    SELECT
        PatientDurableKey,
        startdatebelzutifan,
        MAX(CASE WHEN line_number = 1 THEN treatment_class END) AS line1_class,
        MAX(CASE WHEN line_number = 1 THEN first_class_start_date END) AS line1_start_date,
        MAX(CASE WHEN line_number = 1 THEN last_class_start_date END) AS line1_last_date,
        MAX(CASE WHEN line_number = 1 THEN class_duration_days END) AS line1_duration_days,
        MAX(CASE WHEN line_number = 1 THEN DATEDIFF(day, first_class_start_date, startdatebelzutifan) END) AS line1_days_before_belzutifan,
        MAX(CASE WHEN line_number = 2 THEN treatment_class END) AS line2_class,
        MAX(CASE WHEN line_number = 2 THEN first_class_start_date END) AS line2_start_date,
        MAX(CASE WHEN line_number = 2 THEN last_class_start_date END) AS line2_last_date,
        MAX(CASE WHEN line_number = 2 THEN class_duration_days END) AS line2_duration_days,
        MAX(CASE WHEN line_number = 2 THEN DATEDIFF(day, first_class_start_date, startdatebelzutifan) END) AS line2_days_before_belzutifan,
        MAX(CASE WHEN line_number = 3 THEN treatment_class END) AS line3_class,
        MAX(CASE WHEN line_number = 3 THEN first_class_start_date END) AS line3_start_date,
        MAX(CASE WHEN line_number = 3 THEN last_class_start_date END) AS line3_last_date,
        MAX(CASE WHEN line_number = 3 THEN class_duration_days END) AS line3_duration_days,
        MAX(CASE WHEN line_number = 3 THEN DATEDIFF(day, first_class_start_date, startdatebelzutifan) END) AS line3_days_before_belzutifan,
        MAX(CASE WHEN line_number = 4 THEN treatment_class END) AS line4_class,
        MAX(CASE WHEN line_number = 4 THEN first_class_start_date END) AS line4_start_date,
        MAX(CASE WHEN line_number = 4 THEN last_class_start_date END) AS line4_last_date,
        MAX(CASE WHEN line_number = 4 THEN class_duration_days END) AS line4_duration_days,
        MAX(CASE WHEN line_number = 4 THEN DATEDIFF(day, first_class_start_date, startdatebelzutifan) END) AS line4_days_before_belzutifan,
        MAX(CASE WHEN line_number = 5 THEN treatment_class END) AS line5_class,
        MAX(CASE WHEN line_number = 5 THEN first_class_start_date END) AS line5_start_date,
        MAX(CASE WHEN line_number = 5 THEN last_class_start_date END) AS line5_last_date,
        MAX(CASE WHEN line_number = 5 THEN class_duration_days END) AS line5_duration_days,
        MAX(CASE WHEN line_number = 5 THEN DATEDIFF(day, first_class_start_date, startdatebelzutifan) END) AS line5_days_before_belzutifan,
        MAX(CASE WHEN line_number = 6 THEN treatment_class END) AS line6_class,
        MAX(CASE WHEN line_number = 6 THEN first_class_start_date END) AS line6_start_date,
        MAX(CASE WHEN line_number = 6 THEN last_class_start_date END) AS line6_last_date,
        MAX(CASE WHEN line_number = 6 THEN class_duration_days END) AS line6_duration_days,
        MAX(CASE WHEN line_number = 6 THEN DATEDIFF(day, first_class_start_date, startdatebelzutifan) END) AS line6_days_before_belzutifan
    FROM class_ordered
    GROUP BY
        PatientDurableKey,
        startdatebelzutifan
)
SELECT
    pr.*,
    lp.line1_class,
    lp.line1_start_date,
    lp.line1_last_date,
    lp.line1_duration_days,
    lp.line1_days_before_belzutifan,
    lp.line2_class,
    lp.line2_start_date,
    lp.line2_last_date,
    lp.line2_duration_days,
    lp.line2_days_before_belzutifan,
    lp.line3_class,
    lp.line3_start_date,
    lp.line3_last_date,
    lp.line3_duration_days,
    lp.line3_days_before_belzutifan,
    lp.line4_class,
    lp.line4_start_date,
    lp.line4_last_date,
    lp.line4_duration_days,
    lp.line4_days_before_belzutifan,
    lp.line5_class,
    lp.line5_start_date,
    lp.line5_last_date,
    lp.line5_duration_days,
    lp.line5_days_before_belzutifan,
    lp.line6_class,
    lp.line6_start_date,
    lp.line6_last_date,
    lp.line6_duration_days,
    lp.line6_days_before_belzutifan
INTO #belzutifan_prior_treatment_summary
FROM patient_rollup pr
LEFT JOIN line_pivot lp
    ON pr.PatientDurableKey = lp.PatientDurableKey
   AND pr.startdatebelzutifan = lp.startdatebelzutifan;
