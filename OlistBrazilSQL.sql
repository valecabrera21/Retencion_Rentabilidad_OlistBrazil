WITH ordenesbrz AS (
  SELECT ord.order_id, cl.customer_unique_id AS customer_id
  FROM `Olist_Brazilian_ECommerce.ordenes` ord
  INNER JOIN `Olist_Brazilian_ECommerce.clientes` cl USING (customer_id)
  WHERE order_status = 'delivered' 
),

ordeninfobrz AS (
  SELECT ordbrz.order_id, ordbrz.customer_id, 
  oi.order_item_id AS qty_items, oi.price, (oi.order_item_id * oi.price) AS value, oi.product_id, oi.seller_id
  FROM ordenesbrz ordbrz 
  INNER JOIN `Olist_Brazilian_ECommerce.ordenesinfo` oi USING (order_id)
),

productobrz AS (
  SELECT pr.product_category_name AS category_name,
  oi.customer_id,
  COUNT(DISTINCT oi.order_id) AS num_orders,
  FROM ordeninfobrz oi 
  INNER JOIN `Olist_Brazilian_ECommerce.productos` pr USING (product_id)
  GROUP BY category_name, customer_id
),

clientesbrz AS (
  SELECT category_name,
  COUNT(DISTINCT customer_id) AS total_customers,
  COUNT(DISTINCT CASE WHEN num_orders > 1 THEN customer_id END) AS recurrent_customers,
  COUNT(DISTINCT CASE WHEN num_orders > 1 THEN customer_id END) / COUNT(DISTINCT customer_id) AS retention_rate
  FROM productobrz
  GROUP BY category_name
),

ventasbrz AS (
  SELECT category_name,AVG(order_total_value) AS avg_order_value,
  AVG(items_per_order) AS avg_items_per_order
  FROM (
    SELECT 
      pr.product_category_name AS category_name,
      oi.order_id,
      SUM(oi.value) AS order_total_value,
      SUM(oi.qty_items) AS items_per_order
    FROM ordeninfobrz oi
    INNER JOIN `Olist_Brazilian_ECommerce.productos` pr USING (product_id)
    GROUP BY pr.product_category_name, oi.order_id
  )
  GROUP BY category_name
),

vendedorbrz AS (
  SELECT 
    pr.product_category_name AS category_name,
    oi.seller_id,
    SUM(oi.value) AS total_sales_value,
    DENSE_RANK() OVER (
      PARTITION BY pr.product_category_name 
      ORDER BY SUM(oi.value) DESC
    ) AS seller_rank
  FROM ordeninfobrz oi
  INNER JOIN `Olist_Brazilian_ECommerce.productos` pr USING (product_id)
  GROUP BY pr.product_category_name, oi.seller_id
)

SELECT 
  tn.string_field_1 AS category_name,
  c.total_customers,
  c.recurrent_customers,
  c.retention_rate,
  v.avg_order_value,
  v.avg_items_per_order,
  s.seller_id AS top_seller,
FROM ventasbrz v
JOIN clientesbrz c USING (category_name)
LEFT JOIN (
  SELECT category_name, seller_id
  FROM vendedorbrz
  WHERE seller_rank = 1
) s USING (category_name)
INNER JOIN `Olist_Brazilian_ECommerce.traduccionnombre` tn ON v.category_name = tn.string_field_0
ORDER BY v.avg_order_value DESC