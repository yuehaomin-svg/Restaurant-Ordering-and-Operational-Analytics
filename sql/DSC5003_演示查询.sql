USE restaurant_analytics;

-- ============================================================
-- DSC5003 演示查询
-- 使用方法：
-- 1. 将下面的 order_no 替换为实际演示订单号。
-- 2. 在 DBeaver 中按顺序执行准备段、Q1、Q2、Q3。
-- 3. Q1 展示订单与明细的连接关系。
-- 4. Q2 展示支付与退款是独立记录。
-- 5. Q3 展示财务视图中的 gross_sales、refund_amount、net_sales。
-- ============================================================

-- ------------------------------------------------------------
-- 准备段：填写实际订单号，并确认 selected_order_id 非空
-- ------------------------------------------------------------
SET @demo_order_no = 'R-SEED-0000001';
SET @demo_order_id = (
    SELECT id
    FROM orders
    WHERE order_no = @demo_order_no
);

SELECT
    @demo_order_no AS demo_order_no,
    @demo_order_id AS selected_order_id,
    CASE
        WHEN @demo_order_id IS NULL THEN 'ERROR: order_no not found'
        ELSE 'PASS: order found'
    END AS preparation_status;

-- ------------------------------------------------------------
-- Q1：核验订单、餐桌、明细与菜单的连接
-- 说明：
--   order_items.unit_price 是下单时保存的历史价格。
--   line_total 应等于 quantity * unit_price。
--   如果演示订单只有两条明细，结果会展示两条明细。
-- ------------------------------------------------------------
SELECT
    orders.id AS order_id,
    orders.order_no,
    dining_tables.name AS table_name,
    order_items.id AS order_item_id,
    menu_items.name AS menu_item_name,
    menu_categories.name AS category_name,
    order_items.quantity,
    order_items.unit_price,
    order_items.line_total,
    order_items.quantity * order_items.unit_price AS calculated_line_total,
    CASE
        WHEN order_items.line_total = order_items.quantity * order_items.unit_price
        THEN 'PASS'
        ELSE 'FAIL'
    END AS line_total_check
FROM orders
JOIN dining_tables
    ON dining_tables.id = orders.table_id
JOIN order_items
    ON order_items.order_id = orders.id
JOIN menu_items
    ON menu_items.id = order_items.menu_item_id
JOIN menu_categories
    ON menu_categories.id = menu_items.category_id
WHERE orders.id = @demo_order_id
ORDER BY order_items.id
LIMIT 2;

-- ------------------------------------------------------------
-- Q2：核验支付与退款
-- 讲稿中的示例值：payment = 190，refund = 20。
-- 如果当前订单不是这个演示订单，这里会显示该订单的实际值。
-- ------------------------------------------------------------
SELECT
    orders.id AS order_id,
    orders.order_no,
    payments.id AS payment_id,
    payments.amount AS payment_amount,
    payments.method AS payment_method,
    payments.status AS payment_status,
    COALESCE(SUM(refunds.amount), 0) AS refund_amount
FROM orders
JOIN payments
    ON payments.order_id = orders.id
LEFT JOIN refunds
    ON refunds.payment_id = payments.id
WHERE orders.id = @demo_order_id
GROUP BY
    orders.id,
    orders.order_no,
    payments.id,
    payments.amount,
    payments.method,
    payments.status;

-- ------------------------------------------------------------
-- Q3：核验财务分析视图
-- 预期关系：net_sales = gross_sales - refund_amount
-- 讲稿中的示例值：190 - 20 = 170
-- ------------------------------------------------------------
SELECT
    order_id,
    order_no,
    gross_sales,
    refund_amount,
    net_sales,
    gross_sales - refund_amount AS calculated_net_sales,
    CASE
        WHEN net_sales = gross_sales - refund_amount
        THEN 'PASS'
        ELSE 'FAIL'
    END AS net_sales_check
FROM v_order_financials
WHERE order_id = @demo_order_id;

-- ------------------------------------------------------------
-- 可选 Q4：查看最近创建的候选订单
-- 如果不知道实际 order_no，可以先执行这一段，再复制订单号。
-- ------------------------------------------------------------
SELECT
    orders.id AS order_id,
    orders.order_no,
    item_counts.item_rows,
    orders.total_amount,
    COALESCE(refund_totals.refund_amount, 0) AS refund_amount
FROM orders
LEFT JOIN (
    SELECT order_id, COUNT(*) AS item_rows
    FROM order_items
    GROUP BY order_id
) AS item_counts
    ON item_counts.order_id = orders.id
LEFT JOIN (
    SELECT payments.order_id, SUM(refunds.amount) AS refund_amount
    FROM payments
    JOIN refunds
        ON refunds.payment_id = payments.id
    GROUP BY payments.order_id
) AS refund_totals
    ON refund_totals.order_id = orders.id
ORDER BY orders.id DESC
LIMIT 10;
