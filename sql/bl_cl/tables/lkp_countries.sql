-- LKP_COUNTRIES — reconciles country name spellings across both sources
-- (e.g. '中国'/'España'/'Deutschland' -> 'China'/'Spain'/'Germany').
-- Follows the same lookup pattern as lkp_product_categories etc., rather
-- than the previous hardcoded CASE embedded directly in the staging script.


CREATE TABLE IF NOT EXISTS bl_cl.lkp_countries (
    raw_country_name VARCHAR(200) PRIMARY KEY,
    std_country_name VARCHAR(200) NOT NULL
);
