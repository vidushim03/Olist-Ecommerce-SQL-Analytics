
USE ecommerce_sales;

-- 1. Verify total records in all nine tables
SELECT
    (SELECT COUNT(*) FROM customers) AS customers,
    (SELECT COUNT(*) FROM orders) AS orders,
    (SELECT COUNT(*) FROM order_items) AS order_items,
    (SELECT COUNT(*) FROM products) AS products,
    (SELECT COUNT(*) FROM sellers) AS sellers,
    (SELECT COUNT(*) FROM order_payments) AS payments,
    (SELECT COUNT(*) FROM order_reviews) AS reviews,
    (SELECT COUNT(*) FROM geolocation) AS geolocation,
    (SELECT COUNT(*) FROM category_translation) AS categories;

-- 2. Check duplicate customer IDs
SELECT customer_id, COUNT(*) AS occurrences
FROM customers
GROUP BY customer_id
HAVING COUNT(*) > 1;

-- 3. Check missing order purchase timestamps
SELECT COUNT(*) AS missing_purchase_dates
FROM orders
WHERE order_purchase_timestamp IS NULL;

-- 4. Check unmatched orders and customers
SELECT COUNT(*) AS unmatched_orders
FROM orders o
LEFT JOIN customers c ON o.customer_id = c.customer_id
WHERE c.customer_id IS NULL;

-- 5. Check unmatched order items and orders
SELECT COUNT(*) AS unmatched_order_items
FROM order_items oi
LEFT JOIN orders o ON oi.order_id = o.order_id
WHERE o.order_id IS NULL;

-- 6. Check unmatched products
SELECT COUNT(*) AS unmatched_products
FROM order_items oi
LEFT JOIN products p ON oi.product_id = p.product_id
WHERE oi.product_id IS NOT NULL
AND p.product_id IS NULL;

-- 7. Check unmatched sellers
SELECT COUNT(*) AS unmatched_sellers
FROM order_items oi
LEFT JOIN sellers s ON oi.seller_id = s.seller_id
WHERE oi.seller_id IS NOT NULL
AND s.seller_id IS NULL;

-- 8. Check unmatched payment orders
SELECT COUNT(*) AS unmatched_payment_orders
FROM order_payments op
LEFT JOIN orders o ON op.order_id = o.order_id
WHERE o.order_id IS NULL;

-- 9. Check unmatched review orders
SELECT COUNT(*) AS unmatched_review_orders
FROM order_reviews r
LEFT JOIN orders o ON r.order_id = o.order_id
WHERE r.order_id IS NOT NULL
AND o.order_id IS NULL;

-- 10. Verify foreign key constraints
SELECT
    TABLE_NAME,
    CONSTRAINT_NAME,
    COLUMN_NAME,
    REFERENCED_TABLE_NAME
FROM information_schema.KEY_COLUMN_USAGE
WHERE TABLE_SCHEMA = 'ecommerce_sales'
AND REFERENCED_TABLE_NAME IS NOT NULL
ORDER BY TABLE_NAME, CONSTRAINT_NAME;
