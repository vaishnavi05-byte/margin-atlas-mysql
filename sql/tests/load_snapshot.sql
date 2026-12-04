-- Test fixture only. Run in a NEW EMPTY database, from a directory containing
-- fixture/ with the eight committed source CSVs. No existing table is dropped.
CREATE TABLE dim_channel (channel_id BIGINT PRIMARY KEY, channel VARCHAR(100));
CREATE TABLE dim_category (category_id BIGINT PRIMARY KEY, category VARCHAR(100));
CREATE TABLE dim_customer (
    customer_id BIGINT PRIMARY KEY, region VARCHAR(100), city_tier VARCHAR(100),
    acquisition_channel_id BIGINT, first_order_date DATE NULL
);
CREATE TABLE dim_product (
    product_id BIGINT PRIMARY KEY, category_id BIGINT, product VARCHAR(100),
    list_price_paise BIGINT, unit_cost_paise BIGINT
);
CREATE TABLE dim_date (`date` DATE PRIMARY KEY, `month` CHAR(7), `year` INT, month_number INT);
CREATE TABLE fact_orders (
    order_id VARCHAR(100) PRIMARY KEY, customer_id BIGINT, order_date DATE,
    category_id BIGINT, channel_id BIGINT, payment_method VARCHAR(20),
    promised_date DATE, delivered_date DATE NULL, status VARCHAR(20),
    gross_paise BIGINT, discount_paise BIGINT, refund_paise BIGINT,
    cogs_paise BIGINT, recovered_inventory_paise BIGINT, fulfilment_paise BIGINT,
    payment_fee_paise BIGINT, reverse_logistics_paise BIGINT,
    return_flag INT, late_flag INT, delivery_eligible INT, return_mature INT,
    new_customer INT, net_sales_paise BIGINT, net_product_cost_paise BIGINT,
    contribution_before_marketing_paise BIGINT,
    INDEX customer_lookup (customer_id), INDEX date_channel_lookup (order_date, channel_id)
);
CREATE TABLE fact_order_items (
    line_id VARCHAR(100) PRIMARY KEY, order_id VARCHAR(100), product_id BIGINT,
    quantity INT, gross_paise BIGINT, discount_paise BIGINT, cogs_paise BIGINT,
    INDEX order_lookup (order_id), INDEX product_lookup (product_id)
);
CREATE TABLE fact_marketing (
    `date` DATE, channel_id BIGINT, spend_paise BIGINT, PRIMARY KEY (`date`, channel_id)
);
LOAD DATA LOCAL INFILE 'fixture/dim_channel.csv' INTO TABLE dim_channel
CHARACTER SET utf8mb4 FIELDS TERMINATED BY ',' OPTIONALLY ENCLOSED BY '"'
LINES TERMINATED BY '\n' IGNORE 1 LINES
(channel_id, @channel) SET channel = TRIM(TRAILING '\r' FROM @channel);
LOAD DATA LOCAL INFILE 'fixture/dim_category.csv' INTO TABLE dim_category
CHARACTER SET utf8mb4 FIELDS TERMINATED BY ',' OPTIONALLY ENCLOSED BY '"'
LINES TERMINATED BY '\n' IGNORE 1 LINES
(category_id, @category) SET category = TRIM(TRAILING '\r' FROM @category);
LOAD DATA LOCAL INFILE 'fixture/dim_customer.csv' INTO TABLE dim_customer
CHARACTER SET utf8mb4 FIELDS TERMINATED BY ',' OPTIONALLY ENCLOSED BY '"'
LINES TERMINATED BY '\n' IGNORE 1 LINES
(customer_id, region, city_tier, acquisition_channel_id, @first_order_date)
SET first_order_date = NULLIF(TRIM(TRAILING '\r' FROM @first_order_date), '');
LOAD DATA LOCAL INFILE 'fixture/dim_product.csv' INTO TABLE dim_product
CHARACTER SET utf8mb4 FIELDS TERMINATED BY ',' OPTIONALLY ENCLOSED BY '"'
LINES TERMINATED BY '\n' IGNORE 1 LINES
(product_id, category_id, product, list_price_paise, @unit_cost)
SET unit_cost_paise = TRIM(TRAILING '\r' FROM @unit_cost);
LOAD DATA LOCAL INFILE 'fixture/dim_date.csv' INTO TABLE dim_date
CHARACTER SET utf8mb4 FIELDS TERMINATED BY ',' OPTIONALLY ENCLOSED BY '"'
LINES TERMINATED BY '\n' IGNORE 1 LINES
(`date`, `month`, `year`, @month_number)
SET month_number = TRIM(TRAILING '\r' FROM @month_number);
LOAD DATA LOCAL INFILE 'fixture/fact_orders.csv' INTO TABLE fact_orders
CHARACTER SET utf8mb4 FIELDS TERMINATED BY ',' OPTIONALLY ENCLOSED BY '"'
LINES TERMINATED BY '\n' IGNORE 1 LINES
(order_id, customer_id, order_date, category_id, channel_id, payment_method,
 promised_date, @delivered_date, status, gross_paise, discount_paise, refund_paise,
 cogs_paise, recovered_inventory_paise, fulfilment_paise, payment_fee_paise,
 reverse_logistics_paise, return_flag, late_flag, delivery_eligible, return_mature,
 new_customer, net_sales_paise, net_product_cost_paise, @contribution)
SET delivered_date = NULLIF(@delivered_date, ''),
    contribution_before_marketing_paise = TRIM(TRAILING '\r' FROM @contribution);
LOAD DATA LOCAL INFILE 'fixture/fact_order_items.csv' INTO TABLE fact_order_items
CHARACTER SET utf8mb4 FIELDS TERMINATED BY ',' OPTIONALLY ENCLOSED BY '"'
LINES TERMINATED BY '\n' IGNORE 1 LINES
(line_id, order_id, product_id, quantity, gross_paise, discount_paise, @item_cogs)
SET cogs_paise = TRIM(TRAILING '\r' FROM @item_cogs);
LOAD DATA LOCAL INFILE 'fixture/fact_marketing.csv' INTO TABLE fact_marketing
CHARACTER SET utf8mb4 FIELDS TERMINATED BY ',' OPTIONALLY ENCLOSED BY '"'
LINES TERMINATED BY '\n' IGNORE 1 LINES
(`date`, channel_id, @spend) SET spend_paise = TRIM(TRAILING '\r' FROM @spend);
CREATE SQL SECURITY INVOKER VIEW vw_order_economics AS SELECT * FROM fact_orders;
