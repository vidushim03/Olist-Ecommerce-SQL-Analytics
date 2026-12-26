
USE ecommerce_sales;

-- =====================================================
-- QUERY 1: TOP 10 CUSTOMERS BY REVENUE
-- =====================================================

SELECT
    c.customer_unique_id,
    COUNT(DISTINCT o.order_id) AS total_orders,
    ROUND(SUM(oi.price), 2) AS total_revenue
FROM customers c
JOIN orders o ON c.customer_id = o.customer_id
JOIN order_items oi ON o.order_id = oi.order_id
WHERE o.order_status = 'delivered'
GROUP BY c.customer_unique_id
ORDER BY total_revenue DESC
LIMIT 10;


-- =====================================================
-- QUERY 2: THIRD-HIGHEST ORDER PER CUSTOMER
-- =====================================================

WITH order_totals AS (
    SELECT
        c.customer_unique_id,
        o.order_id,
        SUM(oi.price) AS order_value
    FROM customers c
    JOIN orders o ON c.customer_id = o.customer_id
    JOIN order_items oi ON o.order_id = oi.order_id
    WHERE o.order_status = 'delivered'
    GROUP BY c.customer_unique_id, o.order_id
),
ranked_orders AS (
    SELECT
        customer_unique_id,
        order_id,
        order_value,
        ROW_NUMBER() OVER (
            PARTITION BY customer_unique_id
            ORDER BY order_value DESC, order_id
        ) AS order_rank
    FROM order_totals
)
SELECT
    customer_unique_id,
    order_id,
    ROUND(order_value, 2) AS order_value
FROM ranked_orders
WHERE order_rank = 3
ORDER BY order_value DESC;


-- =====================================================
-- QUERY 3: FIRST AND LATEST ORDER PER CUSTOMER
-- =====================================================

WITH ranked_orders AS (
    SELECT
        c.customer_unique_id,
        o.order_id,
        o.order_purchase_timestamp,
        ROW_NUMBER() OVER (
            PARTITION BY c.customer_unique_id
            ORDER BY o.order_purchase_timestamp ASC, o.order_id
        ) AS first_rank,
        ROW_NUMBER() OVER (
            PARTITION BY c.customer_unique_id
            ORDER BY o.order_purchase_timestamp DESC, o.order_id DESC
        ) AS latest_rank
    FROM customers c
    JOIN orders o ON c.customer_id = o.customer_id
    WHERE o.order_status = 'delivered'
      AND o.order_purchase_timestamp IS NOT NULL
)
SELECT
    customer_unique_id,
    MAX(CASE WHEN first_rank = 1 THEN order_id END) AS first_order_id,
    MAX(CASE WHEN first_rank = 1 THEN order_purchase_timestamp END) AS first_order_date,
    MAX(CASE WHEN latest_rank = 1 THEN order_id END) AS latest_order_id,
    MAX(CASE WHEN latest_rank = 1 THEN order_purchase_timestamp END) AS latest_order_date
FROM ranked_orders
GROUP BY customer_unique_id
ORDER BY first_order_date
LIMIT 20;


-- =====================================================
-- QUERY 4: REPEAT PURCHASE RATE
-- =====================================================

WITH customer_orders AS (
    SELECT
        c.customer_unique_id,
        COUNT(DISTINCT o.order_id) AS total_orders
    FROM customers c
    JOIN orders o ON c.customer_id = o.customer_id
    WHERE o.order_status = 'delivered'
    GROUP BY c.customer_unique_id
)
SELECT
    COUNT(*) AS total_customers,
    SUM(CASE WHEN total_orders >= 2 THEN 1 ELSE 0 END) AS repeat_customers,
    ROUND(
        100.0 * SUM(CASE WHEN total_orders >= 2 THEN 1 ELSE 0 END) / COUNT(*),
        2
    ) AS repeat_purchase_rate
FROM customer_orders;


-- =====================================================
-- QUERY 5: MONTHLY REVENUE
-- =====================================================

SELECT
    DATE_FORMAT(o.order_purchase_timestamp, '%Y-%m') AS month,
    ROUND(SUM(oi.price), 2) AS monthly_revenue,
    COUNT(DISTINCT o.order_id) AS total_orders
FROM orders o
JOIN order_items oi ON o.order_id = oi.order_id
WHERE o.order_status = 'delivered'
GROUP BY DATE_FORMAT(o.order_purchase_timestamp, '%Y-%m')
ORDER BY month;


-- =====================================================
-- QUERY 6: MONTH-OVER-MONTH REVENUE GROWTH
-- =====================================================

WITH monthly_revenue AS (
    SELECT
        DATE_FORMAT(o.order_purchase_timestamp, '%Y-%m') AS month,
        SUM(oi.price) AS revenue
    FROM orders o
    JOIN order_items oi ON o.order_id = oi.order_id
    WHERE o.order_status = 'delivered'
    GROUP BY DATE_FORMAT(o.order_purchase_timestamp, '%Y-%m')
),
revenue_comparison AS (
    SELECT
        month,
        revenue,
        LAG(revenue) OVER (ORDER BY month) AS previous_month_revenue
    FROM monthly_revenue
)
SELECT
    month,
    ROUND(revenue, 2) AS revenue,
    ROUND(previous_month_revenue, 2) AS previous_month_revenue,
    ROUND(
        100.0 * (revenue - previous_month_revenue)
        / NULLIF(previous_month_revenue, 0),
        2
    ) AS mom_growth_percentage
FROM revenue_comparison
ORDER BY month;


-- =====================================================
-- QUERY 7: YEAR-OVER-YEAR REVENUE GROWTH
-- =====================================================

WITH yearly_revenue AS (
    SELECT
        YEAR(o.order_purchase_timestamp) AS year,
        SUM(oi.price) AS revenue
    FROM orders o
    JOIN order_items oi ON o.order_id = oi.order_id
    WHERE o.order_status = 'delivered'
    GROUP BY YEAR(o.order_purchase_timestamp)
),
yearly_comparison AS (
    SELECT
        year,
        revenue,
        LAG(revenue) OVER (ORDER BY year) AS previous_year_revenue
    FROM yearly_revenue
)
SELECT
    year,
    ROUND(revenue, 2) AS revenue,
    ROUND(previous_year_revenue, 2) AS previous_year_revenue,
    ROUND(
        100.0 * (revenue - previous_year_revenue)
        / NULLIF(previous_year_revenue, 0),
        2
    ) AS yoy_growth_percentage
FROM yearly_comparison
ORDER BY year;


-- =====================================================
-- QUERY 8: CUMULATIVE MONTHLY REVENUE
-- =====================================================

WITH monthly_revenue AS (
    SELECT
        DATE_FORMAT(o.order_purchase_timestamp, '%Y-%m') AS month,
        SUM(oi.price) AS revenue
    FROM orders o
    JOIN order_items oi ON o.order_id = oi.order_id
    WHERE o.order_status = 'delivered'
    GROUP BY DATE_FORMAT(o.order_purchase_timestamp, '%Y-%m')
)
SELECT
    month,
    ROUND(revenue, 2) AS monthly_revenue,
    ROUND(
        SUM(revenue) OVER (
            ORDER BY month
            ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW
        ),
        2
    ) AS cumulative_revenue
FROM monthly_revenue
ORDER BY month;


-- =====================================================
-- QUERY 9: BEST-SELLING PRODUCT CATEGORIES
-- =====================================================

SELECT
    COALESCE(
        ct.product_category_name_english,
        p.product_category_name,
        'Unknown'
    ) AS category,
    COUNT(*) AS units_sold,
    ROUND(SUM(oi.price), 2) AS revenue
FROM order_items oi
JOIN orders o ON oi.order_id = o.order_id
JOIN products p ON oi.product_id = p.product_id
LEFT JOIN category_translation ct
    ON p.product_category_name = ct.product_category_name
WHERE o.order_status = 'delivered'
GROUP BY category
ORDER BY units_sold DESC
LIMIT 10;


-- =====================================================
-- QUERY 10: AVERAGE ORDER VALUE
-- =====================================================

WITH order_totals AS (
    SELECT
        o.order_id,
        SUM(oi.price) AS order_value
    FROM orders o
    JOIN order_items oi ON o.order_id = oi.order_id
    WHERE o.order_status = 'delivered'
    GROUP BY o.order_id
)
SELECT
    COUNT(*) AS total_orders,
    ROUND(AVG(order_value), 2) AS average_order_value,
    ROUND(SUM(order_value), 2) AS total_revenue
FROM order_totals;


-- =====================================================
-- QUERY 11: CUSTOMER COHORT RETENTION
-- =====================================================

WITH customer_months AS (
    SELECT DISTINCT
        c.customer_unique_id,
        DATE_FORMAT(o.order_purchase_timestamp, '%Y-%m-01') AS order_month
    FROM customers c
    JOIN orders o ON c.customer_id = o.customer_id
    WHERE o.order_status = 'delivered'
      AND o.order_purchase_timestamp IS NOT NULL
),
cohorts AS (
    SELECT
        customer_unique_id,
        order_month,
        MIN(order_month) OVER (
            PARTITION BY customer_unique_id
        ) AS cohort_month
    FROM customer_months
),
cohort_activity AS (
    SELECT
        cohort_month,
        order_month,
        PERIOD_DIFF(
            DATE_FORMAT(STR_TO_DATE(order_month, '%Y-%m-%d'), '%Y%m'),
            DATE_FORMAT(STR_TO_DATE(cohort_month, '%Y-%m-%d'), '%Y%m')
        ) AS cohort_index,
        COUNT(DISTINCT customer_unique_id) AS active_customers
    FROM cohorts
    GROUP BY cohort_month, order_month
)
SELECT
    cohort_month,
    cohort_index,
    active_customers,
    FIRST_VALUE(active_customers) OVER (
        PARTITION BY cohort_month
        ORDER BY cohort_index
    ) AS cohort_size,
    ROUND(
        100.0 * active_customers /
        FIRST_VALUE(active_customers) OVER (
            PARTITION BY cohort_month
            ORDER BY cohort_index
        ),
        2
    ) AS retention_percentage
FROM cohort_activity
ORDER BY cohort_month, cohort_index;


-- =====================================================
-- QUERY 12: TIME BETWEEN CONSECUTIVE PURCHASES
-- =====================================================

WITH customer_purchase_history AS (
    SELECT
        c.customer_unique_id,
        o.order_id,
        o.order_purchase_timestamp,
        LAG(o.order_purchase_timestamp) OVER (
            PARTITION BY c.customer_unique_id
            ORDER BY o.order_purchase_timestamp, o.order_id
        ) AS previous_purchase
    FROM customers c
    JOIN orders o ON c.customer_id = o.customer_id
    WHERE o.order_status = 'delivered'
      AND o.order_purchase_timestamp IS NOT NULL
)
SELECT
    customer_unique_id,
    order_id,
    order_purchase_timestamp,
    previous_purchase,
    DATEDIFF(
        order_purchase_timestamp,
        previous_purchase
    ) AS days_between_purchases
FROM customer_purchase_history
WHERE previous_purchase IS NOT NULL
ORDER BY days_between_purchases DESC
LIMIT 20;


-- =====================================================
-- QUERY 13: REVENUE CONTRIBUTION BY PAYMENT TYPE
-- =====================================================

WITH delivered_payments AS (
    SELECT
        op.payment_type,
        op.payment_value
    FROM order_payments op
    JOIN orders o ON op.order_id = o.order_id
    WHERE o.order_status = 'delivered'
)
SELECT
    payment_type,
    COUNT(*) AS payment_records,
    ROUND(SUM(payment_value), 2) AS total_payment_value,
    ROUND(
        100.0 * SUM(payment_value) /
        NULLIF(
            (SELECT SUM(payment_value) FROM delivered_payments),
            0
        ),
        2
    ) AS payment_share_percentage
FROM delivered_payments
GROUP BY payment_type
ORDER BY total_payment_value DESC;


-- =====================================================
-- QUERY 14: AVERAGE REVIEW SCORE BY PRODUCT CATEGORY
-- =====================================================

WITH order_category AS (
    SELECT DISTINCT
        oi.order_id,
        COALESCE(
            ct.product_category_name_english,
            p.product_category_name,
            'Unknown'
        ) AS category
    FROM order_items oi
    JOIN products p ON oi.product_id = p.product_id
    LEFT JOIN category_translation ct
        ON p.product_category_name = ct.product_category_name
),
category_reviews AS (
    SELECT
        oc.category,
        r.review_id,
        r.review_score
    FROM order_category oc
    JOIN order_reviews r ON oc.order_id = r.order_id
    JOIN orders o ON r.order_id = o.order_id
    WHERE o.order_status = 'delivered'
)
SELECT
    category,
    COUNT(DISTINCT review_id) AS total_reviews,
    ROUND(AVG(review_score), 2) AS average_review_score
FROM category_reviews
GROUP BY category
HAVING COUNT(DISTINCT review_id) >= 10
ORDER BY average_review_score DESC;


-- =====================================================
-- QUERY 15: RANK SELLERS BY REVENUE
-- =====================================================

WITH seller_revenue AS (
    SELECT
        s.seller_id,
        s.seller_city,
        s.seller_state,
        SUM(oi.price) AS revenue
    FROM sellers s
    JOIN order_items oi ON s.seller_id = oi.seller_id
    JOIN orders o ON oi.order_id = o.order_id
    WHERE o.order_status = 'delivered'
    GROUP BY s.seller_id, s.seller_city, s.seller_state
),
ranked_sellers AS (
    SELECT
        seller_id,
        seller_city,
        seller_state,
        revenue,
        DENSE_RANK() OVER (
            ORDER BY revenue DESC
        ) AS revenue_rank
    FROM seller_revenue
)
SELECT
    seller_id,
    seller_city,
    seller_state,
    ROUND(revenue, 2) AS revenue,
    revenue_rank
FROM ranked_sellers
WHERE revenue_rank <= 10
ORDER BY revenue_rank, seller_id;
