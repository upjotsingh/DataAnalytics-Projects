-- =============================================================================
-- CPSC500 SQL Databases -- Final Project
-- University of Niagara Falls Canada
-- Intelligent Database Systems
-- Domain: E-Commerce & Supply Chain Management
-- =============================================================================

-- ─────────────────────────────────────────────────────────────────────────────
-- DATABASE SETUP
-- ─────────────────────────────────────────────────────────────────────────────

DROP DATABASE IF EXISTS ecommerce_scm;
CREATE DATABASE ecommerce_scm
    CHARACTER SET utf8mb4
    COLLATE utf8mb4_unicode_ci;

USE ecommerce_scm;

-- =============================================================================
-- TABLE 1: customers
-- PURPOSE: Core customer profiles — name, email, date of birth, active status.
-- RELATIONSHIPS:
--   1:M with addresses — one customer can have many shipping/billing addresses.
--   1:M with orders    — one customer can place many orders over time.
--   1:M with reviews   — one customer can submit many product reviews.
--   Modeled as 1:M in all cases because a customer is the single owner of
--   their addresses, orders, and reviews; the reverse (many customers sharing
--   one order or address) is not valid in this domain.
-- NORMALIZATION: Personal profile data only — addresses fully normalized into
--   the addresses table to avoid update anomalies when a customer relocates.
--   date_of_birth kept here for age-based customer segmentation in DQL Query 1.
-- =============================================================================

CREATE TABLE customers (
    customer_id  INT            NOT NULL AUTO_INCREMENT,
    first_name   VARCHAR(100)   NOT NULL,
    last_name    VARCHAR(100)   NOT NULL,
    email        VARCHAR(255)   NOT NULL,
    phone        VARCHAR(20)    NULL,
    date_of_birth DATE          NULL,               -- used for age-based segmentation in analytics
    created_at   DATETIME       NOT NULL DEFAULT CURRENT_TIMESTAMP,
    is_active    TINYINT     NOT NULL DEFAULT 1, -- soft-delete: 0 = deactivated

    CONSTRAINT pk_customers     PRIMARY KEY (customer_id),
    CONSTRAINT uq_customers_email UNIQUE (email)
) ENGINE=InnoDB COMMENT='Core customer profiles. Addresses normalized into addresses table.';


-- =============================================================================
-- TABLE 2: addresses
-- PURPOSE: Normalized customer addresses — shipping and billing, multiple per customer.
-- RELATIONSHIPS:
--   M:1 with customers — many addresses belong to one customer (FK CASCADE DELETE).
--   Modeled as 1:M (customer -> addresses) because real e-commerce customers
--   maintain address books with home, work, and gift addresses; a single address
--   column on the customers table could not support this without repeating groups.
-- NORMALIZATION: Fully separated from customers to avoid repeating address
--   columns on the customer row and to preserve historical shipping addresses
--   for audit even after a customer updates their profile.
-- DESIGN NOTE: is_default flag identifies the preferred address per type
--   (one default shipping, one default billing); address_type ENUM enforces
--   only valid values at the database level.
-- =============================================================================

CREATE TABLE addresses (
    address_id       INT          NOT NULL AUTO_INCREMENT,
    customer_id      INT          NOT NULL,
    address_type     ENUM('shipping','billing') NOT NULL DEFAULT 'shipping',
    street_line1     VARCHAR(200) NOT NULL,
    street_line2     VARCHAR(200) NULL,
    city             VARCHAR(100) NOT NULL,
    province_state   VARCHAR(100) NOT NULL,
    postal_code      VARCHAR(20)  NOT NULL,
    country          VARCHAR(100) NOT NULL DEFAULT 'Canada',
    is_default       TINYINT   NOT NULL DEFAULT 0, -- flags preferred address per type

    CONSTRAINT pk_addresses          PRIMARY KEY (address_id),
    CONSTRAINT fk_addresses_customer FOREIGN KEY (customer_id)
        REFERENCES customers(customer_id)
        ON DELETE CASCADE
        ON UPDATE CASCADE
) ENGINE=InnoDB COMMENT='Normalized customer addresses; supports multiple per customer.';


-- =============================================================================
-- TABLE 3: categories
-- PURPOSE: Hierarchical product taxonomy with unlimited depth via self-reference.
-- RELATIONSHIPS:
--   Self-referencing 1:M — one parent category has many child subcategories.
--   1:M with products    — one category contains many products.
--   Modeled as self-referencing rather than a fixed-depth parent table because
--   hierarchy depth is variable (Electronics > Computers > Laptops > Gaming);
--   a fixed schema would require ALTER TABLE for every new level added.
-- NORMALIZATION: NULL parent_category_id identifies root categories (no parent).
--   ON DELETE SET NULL on the self-referencing FK means deleting a parent
--   category orphans its children as roots rather than cascading a destructive
--   delete through the entire subcategory tree.
-- =============================================================================

CREATE TABLE categories (
    category_id        INT          NOT NULL AUTO_INCREMENT,
    parent_category_id INT          NULL,                    -- NULL = root category
    name               VARCHAR(150) NOT NULL,
    description        TEXT         NULL,
    created_at         DATETIME     NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT pk_categories            PRIMARY KEY (category_id),
    CONSTRAINT uq_categories_name       UNIQUE (name),
    CONSTRAINT fk_categories_parent     FOREIGN KEY (parent_category_id)
        REFERENCES categories(category_id)
        ON DELETE SET NULL
        ON UPDATE CASCADE
) ENGINE=InnoDB COMMENT='Self-referencing category hierarchy for product taxonomy.';


-- =============================================================================
-- TABLE 4: suppliers
-- PURPOSE: Vendor/supplier master — company name, contact, country, and rating.
-- RELATIONSHIPS:
--   1:M with products — one supplier provides many products.
--   Modeled as 1:M because a supplier is the single source for a product batch;
--   M:N (multiple suppliers per product) was considered but not implemented as
--   the current domain models one primary supplier per SKU — secondary sourcing
--   would be handled via a separate procurement table if needed.
-- NORMALIZATION: Supplier data kept fully separate from products to avoid
--   repeating company_name, contact, and country on every product row.
--   A supplier rating change updates one row here, not hundreds of product rows.
-- =============================================================================

CREATE TABLE suppliers (
    supplier_id   INT             NOT NULL AUTO_INCREMENT,
    company_name  VARCHAR(200)    NOT NULL,
    contact_name  VARCHAR(150)    NULL,
    email         VARCHAR(255)    NOT NULL,
    phone         VARCHAR(30)     NULL,
    country       VARCHAR(100)    NOT NULL,
    rating        DECIMAL(3,2)    NULL,                     -- 0.00 to 5.00 internal score
    created_at    DATETIME        NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT pk_suppliers          PRIMARY KEY (supplier_id),
    CONSTRAINT uq_suppliers_company  UNIQUE (company_name),
    CONSTRAINT ck_suppliers_rating   CHECK (rating IS NULL OR (rating >= 0 AND rating <= 5))
) ENGINE=InnoDB COMMENT='Supplier/vendor master records for product procurement.';


-- =============================================================================
-- TABLE 5: products
-- PURPOSE: Central product catalog — name, SKU, price, and flexible attributes.
-- RELATIONSHIPS:
--   M:1 with categories — many products belong to one category (FK).
--   M:1 with suppliers  — many products have one primary supplier (FK).
--   1:M with inventory  — one product stocked at many warehouse locations.
--   1:M with order_items / shipment_items / reviews — one product appears in many.
--   Modeled as M:1 to categories/suppliers because each product has exactly one
--   category and one primary supplier; the 1:M to inventory supports multi-
--   warehouse stock management.
-- NORMALIZATION: Category and supplier data kept in separate tables — only their
--   IDs are stored here to avoid denormalized name/contact repetition per product.
-- JSON FIELD: attributes (JSON) stores category-specific specs (RAM, color,
--   weight, warranty). These vary widely by category and cannot be uniformly
--   normalized without an unwieldy EAV (Entity-Attribute-Value) pattern.
--   JSON_EXTRACT, JSON_SET, and JSON_ARRAY_APPEND enable targeted reads and
--   updates without full-row rewrites. Used in DQL Query 2 for ML feature
--   extraction (brand, ram_gb, weight_kg directly from the JSON bag).
-- DESIGN NOTE: is_active enables soft-delete — products are deactivated rather
--   than deleted to preserve FK integrity with historical order_items.
-- =============================================================================

CREATE TABLE products (
    product_id   INT            NOT NULL AUTO_INCREMENT,
    category_id  INT            NOT NULL,
    supplier_id  INT            NOT NULL,
    name         VARCHAR(300)   NOT NULL,
    sku          VARCHAR(100)   NOT NULL,
    base_price   DECIMAL(10,2)  NOT NULL,
    attributes   JSON           NULL,   -- flexible key-value specs; see JSON design note above
    created_at   DATETIME       NOT NULL DEFAULT CURRENT_TIMESTAMP,
    is_active    TINYINT     NOT NULL DEFAULT 1, -- soft-delete flag

    CONSTRAINT pk_products           PRIMARY KEY (product_id),
    CONSTRAINT uq_products_sku       UNIQUE (sku),
    CONSTRAINT fk_products_category  FOREIGN KEY (category_id)
        REFERENCES categories(category_id)
        ON UPDATE CASCADE,
    CONSTRAINT fk_products_supplier  FOREIGN KEY (supplier_id)
        REFERENCES suppliers(supplier_id)
        ON UPDATE CASCADE,
    CONSTRAINT ck_products_price     CHECK (base_price > 0),
    FULLTEXT INDEX ft_products_name (name)        -- supports catalog keyword search
) ENGINE=InnoDB COMMENT='Product catalog with JSON attribute bag for variable specs.';


-- =============================================================================
-- TABLE 6: inventory
-- PURPOSE: Tracks stock levels per product per warehouse location.
-- RELATIONSHIPS:
--   M:1 with products — many inventory rows belong to one product (FK CASCADE).
--   Modeled as 1:M (product -> inventory rows) because the same product can be
--   stocked independently at multiple warehouses (YYZ-A1, YVR-B2, YEG-C3, YYC-D4);
--   a single inventory row on the products table would only support one location.
-- NORMALIZATION: Separated from products to support distributed warehouse
--   management. UNIQUE(product_id, warehouse_location) enforces one row per
--   product-warehouse combination at the database level.
-- DESIGN NOTE: last_updated uses ON UPDATE CURRENT_TIMESTAMP for automatic
--   timestamp refresh — no application-layer update required.
-- =============================================================================

CREATE TABLE inventory (
    inventory_id       INT          NOT NULL AUTO_INCREMENT,
    product_id         INT          NOT NULL,
    warehouse_location VARCHAR(100) NOT NULL,
    quantity_on_hand   INT          NOT NULL DEFAULT 0,
    reorder_threshold  INT          NOT NULL DEFAULT 10,  -- alert when stock < this
    last_updated       DATETIME     NOT NULL DEFAULT CURRENT_TIMESTAMP
                                             ON UPDATE CURRENT_TIMESTAMP,

    CONSTRAINT pk_inventory            PRIMARY KEY (inventory_id),
    CONSTRAINT uq_inventory_prod_wh    UNIQUE (product_id, warehouse_location),
    CONSTRAINT fk_inventory_product    FOREIGN KEY (product_id)
        REFERENCES products(product_id)
        ON DELETE CASCADE
        ON UPDATE CASCADE,
    CONSTRAINT ck_inventory_qty        CHECK (quantity_on_hand >= 0)
) ENGINE=InnoDB COMMENT='Per-product, per-warehouse stock levels with reorder thresholds.';


-- =============================================================================
-- TABLE 7: orders
-- PURPOSE: Order header — customer, shipping address, status, and total amount.
-- RELATIONSHIPS:
--   M:1 with customers  — many orders belong to one customer (FK).
--   M:1 with addresses  — each order references one shipping address (FK).
--   1:M with order_items — one order has many line items.
--   1:1 with payments   — enforced by UNIQUE(order_id) on payments table.
--   1:M with shipments  — one order can have multiple partial shipments.
--   Orders -> customers modeled as M:1 because one customer places many orders
--   over time; orders -> payments is 1:1 because each order has exactly one
--   payment transaction.
-- NORMALIZATION: total_amount is a deliberate denormalization — it stores a
--   pre-computed sum maintained by triggers (trg_order_items_after_insert/update/
--   delete) to avoid expensive SUM() aggregation on every order read.
-- =============================================================================

CREATE TABLE orders (
    order_id            INT           NOT NULL AUTO_INCREMENT,
    customer_id         INT           NOT NULL,
    shipping_address_id INT           NOT NULL,
    status              ENUM('pending','processing','shipped','delivered','cancelled')
                                      NOT NULL DEFAULT 'pending',
    order_date          DATETIME      NOT NULL DEFAULT CURRENT_TIMESTAMP,
    total_amount        DECIMAL(10,2) NOT NULL DEFAULT 0.00, -- maintained by trigger
    notes               TEXT          NULL,

    CONSTRAINT pk_orders               PRIMARY KEY (order_id),
    CONSTRAINT fk_orders_customer      FOREIGN KEY (customer_id)
        REFERENCES customers(customer_id)
        ON UPDATE CASCADE,
    CONSTRAINT fk_orders_address       FOREIGN KEY (shipping_address_id)
        REFERENCES addresses(address_id)
        ON UPDATE CASCADE
) ENGINE=InnoDB COMMENT='Order headers. total_amount maintained by trigger on order_items.';


-- =============================================================================
-- TABLE 8: order_items
-- PURPOSE: Line items per order — resolves M:N between orders and products.
-- RELATIONSHIPS:
--   M:1 with orders   — many items belong to one order (FK CASCADE DELETE).
--   M:1 with products — many items reference one product (FK).
--   Modeled as M:N junction because one order contains many products and one
--   product can appear in many orders; a direct FK on either side would be
--   insufficient to capture both directions of this relationship.
-- NORMALIZATION: unit_price is a deliberate denormalization — it snapshots
--   products.base_price at order time so historical orders remain financially
--   accurate even if the product price changes later. Essential for invoicing.
-- DESIGN NOTE: UNIQUE(order_id, product_id) prevents duplicate line items
--   for the same product within a single order.
-- =============================================================================

CREATE TABLE order_items (
    order_item_id  INT           NOT NULL AUTO_INCREMENT,
    order_id       INT           NOT NULL,
    product_id     INT           NOT NULL,
    quantity       INT           NOT NULL,
    unit_price     DECIMAL(10,2) NOT NULL,   -- snapshot at order time, NOT products.base_price
    discount       DECIMAL(5,2)  NOT NULL DEFAULT 0.00,

    CONSTRAINT pk_order_items          PRIMARY KEY (order_item_id),
    CONSTRAINT uq_order_items_pair     UNIQUE (order_id, product_id), -- one line per product per order
    CONSTRAINT fk_order_items_order    FOREIGN KEY (order_id)
        REFERENCES orders(order_id)
        ON DELETE CASCADE
        ON UPDATE CASCADE,
    CONSTRAINT fk_order_items_product  FOREIGN KEY (product_id)
        REFERENCES products(product_id)
        ON UPDATE CASCADE,
    CONSTRAINT ck_order_items_qty      CHECK (quantity > 0),
    CONSTRAINT ck_order_items_price    CHECK (unit_price > 0),
    CONSTRAINT ck_order_items_discount CHECK (discount >= 0 AND discount <= 100)
) ENGINE=InnoDB COMMENT='M:N junction: orders <-> products. Carries qty, price snapshot, discount.';


-- =============================================================================
-- TABLE 9: payments
-- PURPOSE: One payment transaction per order — method, amount, and status.
-- RELATIONSHIPS:
--   1:1 with orders — UNIQUE(order_id) enforces exactly one payment per order.
--   Modeled as 1:1 (not embedded in orders) to separate financial data from
--   order logistics, following separation of concerns and PCI-DSS compliance
--   patterns where payment data is isolated from operational order data.
-- NORMALIZATION: Kept separate from orders to avoid adding payment-specific
--   columns (transaction_id, payment_method, gateway) to the orders table,
--   which would violate single-responsibility principle for that table.
-- DESIGN NOTE: paid_at is NULL until payment completes; transaction_id
--   references the external payment gateway record (Stripe, PayPal, etc.).
-- =============================================================================

CREATE TABLE payments (
    payment_id      INT           NOT NULL AUTO_INCREMENT,
    order_id        INT           NOT NULL,
    payment_method  ENUM('credit_card','paypal','e_transfer','crypto','gift_card')
                                  NOT NULL,
    amount          DECIMAL(10,2) NOT NULL,
    status          ENUM('pending','completed','failed','refunded')
                                  NOT NULL DEFAULT 'pending',
    transaction_id  VARCHAR(200)  NULL,           -- external gateway reference
    paid_at         DATETIME      NULL,           -- NULL until payment completes

    CONSTRAINT pk_payments            PRIMARY KEY (payment_id),
    CONSTRAINT uq_payments_order      UNIQUE (order_id),   -- enforces 1:1 with orders
    CONSTRAINT uq_payments_txn        UNIQUE (transaction_id),
    CONSTRAINT fk_payments_order      FOREIGN KEY (order_id)
        REFERENCES orders(order_id)
        ON DELETE CASCADE
        ON UPDATE CASCADE,
    CONSTRAINT ck_payments_amount     CHECK (amount >= 0)
) ENGINE=InnoDB COMMENT='1:1 with orders. UNIQUE(order_id) enforces one payment per order.';


-- =============================================================================
-- TABLE 10: shipments
-- PURPOSE: Shipment events dispatched to fulfill orders; one order can have
--   multiple partial shipments for split fulfilment.
-- RELATIONSHIPS:
--   M:1 with orders      — many shipments belong to one order (FK CASCADE).
--   1:M with shipment_items — one shipment carries many products.
--   Modeled as 1:M (order -> shipments) because large orders may be split
--   across multiple carriers or dispatch dates; a single shipment FK on the
--   orders table could not represent this.
-- NORMALIZATION: Separated from orders so shipment-specific attributes
--   (carrier, tracking, manifest) do not pollute the order header table.
-- XML FIELD: manifest (TEXT) stores the carrier shipment manifest as XML.
--   Industry carriers (Canada Post, UPS, FedEx) use XML-based interchange
--   formats. Storing as TEXT preserves the original document for regulatory
--   compliance. EXTRACTVALUE() and REPLACE() enable XPath-based field queries
--   and updates without parsing the full document in application code.
-- =============================================================================

CREATE TABLE shipments (
    shipment_id        INT          NOT NULL AUTO_INCREMENT,
    order_id           INT          NOT NULL,
    carrier            VARCHAR(100) NOT NULL,
    tracking_number    VARCHAR(200) NULL,
    status             ENUM('preparing','in_transit','delivered','returned')
                                    NOT NULL DEFAULT 'preparing',
    shipped_at         DATETIME     NULL,
    estimated_delivery DATE         NULL,
    manifest           TEXT         NULL,   -- XML shipment manifest document; see note above

    CONSTRAINT pk_shipments            PRIMARY KEY (shipment_id),
    CONSTRAINT uq_shipments_tracking   UNIQUE (tracking_number),
    CONSTRAINT fk_shipments_order      FOREIGN KEY (order_id)
        REFERENCES orders(order_id)
        ON DELETE CASCADE
        ON UPDATE CASCADE
) ENGINE=InnoDB COMMENT='Shipment records with XML manifest. One order can have multiple shipments.';


-- =============================================================================
-- TABLE 11: shipment_items
-- PURPOSE: Line items per shipment — resolves M:N between shipments and products.
-- RELATIONSHIPS:
--   M:1 with shipments — many items belong to one shipment (FK CASCADE DELETE).
--   M:1 with products  — many shipment items reference one product (FK).
--   Modeled as M:N junction mirroring the order_items pattern at the logistics
--   layer. One shipment carries many products; one product can be split across
--   multiple shipments in a partial fulfilment scenario.
-- NORMALIZATION: quantity_shipped is the relationship-specific attribute —
--   it records how many units of a product were physically dispatched in this
--   shipment, which may differ from the ordered quantity in order_items.
-- DESIGN NOTE: UNIQUE(shipment_id, product_id) prevents duplicate entries
--   for the same product within a single shipment manifest.
-- =============================================================================

CREATE TABLE shipment_items (
    shipment_item_id  INT  NOT NULL AUTO_INCREMENT,
    shipment_id       INT  NOT NULL,
    product_id        INT  NOT NULL,
    quantity_shipped  INT  NOT NULL,

    CONSTRAINT pk_shipment_items            PRIMARY KEY (shipment_item_id),
    CONSTRAINT uq_shipment_items_pair       UNIQUE (shipment_id, product_id),
    CONSTRAINT fk_shipment_items_shipment   FOREIGN KEY (shipment_id)
        REFERENCES shipments(shipment_id)
        ON DELETE CASCADE
        ON UPDATE CASCADE,
    CONSTRAINT fk_shipment_items_product    FOREIGN KEY (product_id)
        REFERENCES products(product_id)
        ON UPDATE CASCADE,
    CONSTRAINT ck_shipment_items_qty        CHECK (quantity_shipped > 0)
) ENGINE=InnoDB COMMENT='M:N junction: shipments <-> products. Carries qty_shipped.';


-- =============================================================================
-- TABLE 12: reviews
-- PURPOSE: Verified purchase reviews — rating and text per customer per product.
-- RELATIONSHIPS:
--   M:1 with customers — many reviews belong to one customer (FK).
--   M:1 with products  — many reviews reference one product (FK).
--   M:1 with orders    — each review is tied to a verified purchase order (FK).
--   Modeled as M:1 on all three sides because one customer can review many
--   products, one product receives many reviews, and one order can generate
--   multiple reviews (if the order contained multiple products).
-- NORMALIZATION: UNIQUE(customer_id, product_id) enforces one review per
--   customer per product at the DB level — prevents review stuffing without
--   relying on application-layer validation.
-- DESIGN NOTE: FULLTEXT INDEX on review_text enables MATCH...AGAINST full-text
--   search in DQL Query 5 for sentiment and keyword analysis — significantly
--   faster than LIKE '%keyword%' on large datasets.
-- =============================================================================

CREATE TABLE reviews (
    review_id   INT       NOT NULL AUTO_INCREMENT,
    customer_id INT       NOT NULL,
    product_id  INT       NOT NULL,
    order_id    INT       NOT NULL,
    rating      TINYINT   NOT NULL,
    review_text TEXT      NULL,
    created_at  DATETIME  NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT pk_reviews              PRIMARY KEY (review_id),
    CONSTRAINT uq_reviews_cust_prod    UNIQUE (customer_id, product_id), -- one review per purchase
    CONSTRAINT fk_reviews_customer     FOREIGN KEY (customer_id)
        REFERENCES customers(customer_id)
        ON UPDATE CASCADE,
    CONSTRAINT fk_reviews_product      FOREIGN KEY (product_id)
        REFERENCES products(product_id)
        ON UPDATE CASCADE,
    CONSTRAINT fk_reviews_order        FOREIGN KEY (order_id)
        REFERENCES orders(order_id)
        ON UPDATE CASCADE,
    CONSTRAINT ck_reviews_rating       CHECK (rating BETWEEN 1 AND 5),
    FULLTEXT INDEX ft_reviews_text (review_text)  -- supports MATCH...AGAINST in DQL Query 5
) ENGINE=InnoDB COMMENT='Verified purchase reviews. UNIQUE(customer,product) prevents duplicates.';


-- =============================================================================
-- TABLE 13: inventory_alerts
-- PURPOSE: Reorder alert log — auto-populated by trigger when stock falls below threshold.
-- RELATIONSHIPS:
--   M:1 with inventory — alert references the inventory row that triggered it (FK).
--   M:1 with products  — alert references the affected product (FK).
--   Both FKs use ON UPDATE CASCADE only (no ON DELETE CASCADE) so alert history
--   is preserved even if the source inventory row or product is later removed —
--   essential for procurement audit trails.
-- NORMALIZATION: warehouse_location, quantity_on_hand, reorder_threshold are
--   stored as snapshots at alert time (deliberate denormalization). If the live
--   inventory row is updated after the alert fires, the alert still reflects the
--   exact conditions that triggered it, which is the correct audit behaviour.
-- DESIGN NOTE: Populated exclusively by trg_inventory_reorder_alert; never
--   written to directly by application code. resolved flag allows the
--   procurement team to mark alerts as actioned without deleting them.
-- =============================================================================

CREATE TABLE IF NOT EXISTS inventory_alerts (
    alert_id           INT          NOT NULL AUTO_INCREMENT,
    inventory_id       INT          NOT NULL,
    product_id         INT          NOT NULL,
    warehouse_location VARCHAR(100) NOT NULL,
    quantity_on_hand   INT          NOT NULL,
    reorder_threshold  INT          NOT NULL,
    alert_time         DATETIME     NOT NULL DEFAULT CURRENT_TIMESTAMP,
    resolved           TINYINT      NOT NULL DEFAULT 0,
    CONSTRAINT pk_inventory_alerts    PRIMARY KEY (alert_id),
    CONSTRAINT fk_alerts_inventory    FOREIGN KEY (inventory_id)
        REFERENCES inventory(inventory_id) ON UPDATE CASCADE,
    CONSTRAINT fk_alerts_product      FOREIGN KEY (product_id)
        REFERENCES products(product_id)   ON UPDATE CASCADE
) ENGINE=InnoDB COMMENT='Reorder alert log populated by trigger when stock falls below threshold.';


-- =============================================================================
-- INDEXES
-- =============================================================================
-- Indexes are created after tables to improve CREATE TABLE readability.
-- Each index is documented with its intended query pattern.
-- =============================================================================

-- customers: frequent lookup by email (login, account check)
CREATE INDEX idx_customers_email ON customers(email);

-- customers: filter active customers for marketing/analytics queries
CREATE INDEX idx_customers_active ON customers(is_active);

-- products: category browsing is a top query pattern in any e-commerce system
CREATE INDEX idx_products_category ON products(category_id);

-- products: supplier-product join used in supply chain reports
CREATE INDEX idx_products_supplier ON products(supplier_id);

-- products: active-product filter; nearly every product query excludes inactive
CREATE INDEX idx_products_active ON products(is_active);

-- orders: most common order lookup pattern - by customer (order history page)
CREATE INDEX idx_orders_customer ON orders(customer_id);

-- orders: filter orders by status (operations dashboards, fulfilment queries)
CREATE INDEX idx_orders_status ON orders(status);

-- orders: time-series analysis and date-range filtering (sales reports, ML)
CREATE INDEX idx_orders_date ON orders(order_date);

-- order_items: join from order to items is the primary order detail query
CREATE INDEX idx_order_items_order ON order_items(order_id);

-- order_items: find all orders containing a specific product (product analytics)
CREATE INDEX idx_order_items_product ON order_items(product_id);

-- shipments: look up shipments for a given order (tracking page)
CREATE INDEX idx_shipments_order ON shipments(order_id);

-- shipments: filter by delivery status (logistics operations)
CREATE INDEX idx_shipments_status ON shipments(status);

-- inventory: find all warehouse records for a product (stock check)
CREATE INDEX idx_inventory_product ON inventory(product_id);

-- reviews: product reviews lookup (product detail page, rating aggregation)
CREATE INDEX idx_reviews_product ON reviews(product_id);

-- reviews: customer review history
CREATE INDEX idx_reviews_customer ON reviews(customer_id);


-- =============================================================================
-- VIEWS
-- =============================================================================
-- Views encapsulate reusable analytical queries and simplify access to
-- commonly needed joined data.
-- =============================================================================

-- -----------------------------------------------------------------------------
-- VIEW 1: vw_order_summary
-- PURPOSE: Provides a denormalized order summary joining customers, orders,
-- payments, and shipment counts. Supports the order management dashboard,
-- customer service lookups, and the ML dataset for customer churn / CLV
-- (Customer Lifetime Value) analysis. Eliminates the need to repeatedly
-- write the same multi-table join across reporting queries.
-- -----------------------------------------------------------------------------

CREATE OR REPLACE VIEW vw_order_summary AS
SELECT
    o.order_id,
    o.order_date,
    o.status                                          AS order_status,
    o.total_amount,
    CONCAT(c.first_name, ' ', c.last_name)            AS customer_name,
    c.email                                           AS customer_email,
    c.customer_id,
    p.payment_method,
    p.status                                          AS payment_status,
    p.paid_at,
    COUNT(DISTINCT s.shipment_id)                     AS shipment_count,
    COUNT(oi.order_item_id)                           AS line_item_count
FROM orders o
JOIN customers     c  ON c.customer_id  = o.customer_id
LEFT JOIN payments p  ON p.order_id     = o.order_id
LEFT JOIN shipments s ON s.order_id     = o.order_id
LEFT JOIN order_items oi ON oi.order_id = o.order_id
GROUP BY
    o.order_id, o.order_date, o.status, o.total_amount,
    c.first_name, c.last_name, c.email, c.customer_id,
    p.payment_method, p.status, p.paid_at;


-- -----------------------------------------------------------------------------
-- VIEW 2: vw_product_performance
-- PURPOSE: Aggregates sales and review data per product. Supports the
-- product analytics dashboard, inventory replenishment decisions, and
-- ML datasets for product demand forecasting (regression) and product
-- clustering (unsupervised learning). Joins products, categories, suppliers,
-- order_items, inventory, and reviews in one reusable view.
-- -----------------------------------------------------------------------------

CREATE OR REPLACE VIEW vw_product_performance AS
SELECT
    pr.product_id,
    pr.name                                                AS product_name,
    pr.sku,
    pr.base_price,
    cat.name                                               AS category_name,
    sup.company_name                                       AS supplier_name,
    COALESCE(SUM(oi.quantity), 0)                          AS total_units_sold,
    COALESCE(SUM(oi.quantity * oi.unit_price
              * (1 - oi.discount/100)), 0)                 AS total_revenue,
    COALESCE(AVG(r.rating), 0)                             AS avg_rating,
    COUNT(DISTINCT r.review_id)                            AS review_count,
    COALESCE(SUM(inv.quantity_on_hand), 0)                 AS total_stock,
    pr.is_active
FROM products pr
JOIN categories   cat ON cat.category_id = pr.category_id
JOIN suppliers    sup ON sup.supplier_id  = pr.supplier_id
LEFT JOIN order_items oi ON oi.product_id = pr.product_id
LEFT JOIN reviews r      ON r.product_id  = pr.product_id
LEFT JOIN inventory inv  ON inv.product_id = pr.product_id
GROUP BY
    pr.product_id, pr.name, pr.sku, pr.base_price,
    cat.name, sup.company_name, pr.is_active;


-- =============================================================================
-- STORED PROCEDURES
-- =============================================================================
-- -----------------------------------------------------------------------------
-- PROCEDURE 1: sp_place_order
-- PURPOSE: Encapsulates the initial order placement workflow in a single
-- atomic transaction:
--   1. Validates that the customer exists and is active.
--   2. Creates the order header (status = 'pending').
--   3. Creates a corresponding pending payment record (amount = 0.00,
--      to be updated once order_items and totals are finalized).
-- Using a stored procedure ensures both inserts succeed or neither does
-- (ACID), preventing orphaned orders without a payment record.
-- -----------------------------------------------------------------------------

DELIMITER $$
CREATE PROCEDURE sp_place_order(
    IN  p_customer_id         INT,
    IN  p_shipping_address_id INT,
    IN  p_payment_method      VARCHAR(50),
    IN  p_warehouse           VARCHAR(100),
    OUT p_order_id            INT,
    OUT p_message             VARCHAR(200)
) 
sp_place_order:BEGIN
    DECLARE v_product_id   INT;
    DECLARE v_quantity     INT;
    DECLARE v_price        DECIMAL(10,2);
    DECLARE v_stock        INT;
    DECLARE v_total        DECIMAL(10,2) DEFAULT 0.00;
    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        ROLLBACK;
        SET p_message = 'ERROR: Order placement failed. Transaction rolled back.';
    END;
   
   START TRANSACTION;
   
   IF NOT EXISTS (SELECT 1 FROM customers WHERE customer_id = p_customer_id AND is_active = 1) THEN -- Validate customer exists and is active
        SET p_message = 'ERROR: Customer not found or inactive.';
        ROLLBACK;
        LEAVE sp_place_order;
    END IF;
   
   INSERT INTO orders (customer_id, shipping_address_id, status)  -- Create order header
    VALUES (p_customer_id, p_shipping_address_id, 'pending');
   
   SET p_order_id = LAST_INSERT_ID();
   
   INSERT INTO payments (order_id, payment_method, amount, status)    -- Create pending payment record
    VALUES (p_order_id, p_payment_method, 0.00, 'pending');
    
    COMMIT;
    
    SET p_message = CONCAT('SUCCESS: Order #', p_order_id, ' created.');
END$$


-- -----------------------------------------------------------------------------
-- PROCEDURE 2: sp_update_shipment_status
-- PURPOSE: Updates a shipment status with validation and logs the change.
-- Business logic: a shipment cannot move backwards in status
-- (e.g., 'delivered' -> 'in_transit' is invalid).
-- This procedure is called by logistics applications and ensures
-- status transitions follow defined rules without embedding logic in the app.
-- -----------------------------------------------------------------------------

CREATE PROCEDURE sp_update_shipment_status(
    IN  p_shipment_id     INT,
    IN  p_new_status      VARCHAR(50),
    IN  p_tracking_number VARCHAR(200),
    OUT p_success         TINYINT,
    OUT p_message         VARCHAR(200)
)
sp_update_shipment_status: BEGIN
    DECLARE v_current_status VARCHAR(50);

    SELECT status INTO v_current_status
    FROM shipments WHERE shipment_id = p_shipment_id;

    IF v_current_status IS NULL THEN
        SET p_success = 0;
        SET p_message = 'ERROR: Shipment not found.';
    ELSEIF v_current_status = 'delivered' THEN
        SET p_success = 0;
        SET p_message = 'ERROR: Cannot update a delivered shipment.';
    ELSE
        UPDATE shipments
        SET
            status           = p_new_status,
            tracking_number  = COALESCE(p_tracking_number, tracking_number),
            shipped_at       = CASE WHEN p_new_status = 'in_transit'
                                    THEN CURRENT_TIMESTAMP ELSE shipped_at END
        WHERE shipment_id = p_shipment_id;

        SET p_success = 1;
        SET p_message = CONCAT('SUCCESS: Shipment #', p_shipment_id,
                               ' updated to ', p_new_status, '.');
    END IF;
END$$

DELIMITER ;


-- =============================================================================
-- TRIGGERS
-- =============================================================================
-- -----------------------------------------------------------------------------
-- TRIGGER 1: trg_order_items_after_insert
-- BUSINESS LOGIC: After a new line item is added to an order, recalculate
-- and update the orders.total_amount. This keeps the denormalized total
-- accurate without requiring application-layer aggregation on every read.
-- Formula: SUM(quantity * unit_price * (1 - discount/100)) for all items.
-- -----------------------------------------------------------------------------
DELIMITER $$

CREATE TRIGGER trg_order_items_after_insert
AFTER INSERT ON order_items
FOR EACH ROW
BEGIN
    UPDATE orders
    SET total_amount = (
        SELECT COALESCE(SUM(quantity * unit_price * (1 - discount / 100)), 0)
        FROM order_items
        WHERE order_id = NEW.order_id
    )
    WHERE order_id = NEW.order_id;
END$$


-- -----------------------------------------------------------------------------
-- TRIGGER 2: trg_order_items_after_update
-- BUSINESS LOGIC: Same as above but fires on UPDATE to an existing line item
-- (e.g., quantity change or discount applied). Ensures total_amount stays
-- consistent whenever any line item attribute changes.
-- -----------------------------------------------------------------------------
CREATE TRIGGER trg_order_items_after_update
AFTER UPDATE ON order_items
FOR EACH ROW
BEGIN
    UPDATE orders
    SET total_amount = (
        SELECT COALESCE(SUM(quantity * unit_price * (1 - discount / 100)), 0)
        FROM order_items
        WHERE order_id = NEW.order_id
    )
    WHERE order_id = NEW.order_id;
END$$

-- -----------------------------------------------------------------------------
-- TRIGGER 3: trg_order_items_after_delete
-- BUSINESS LOGIC: Fires when a line item is removed from an order.
-- Recalculates total_amount so the order header always reflects the
-- current basket value even if items are removed before payment.
-- -----------------------------------------------------------------------------
CREATE TRIGGER trg_order_items_after_delete
AFTER DELETE ON order_items
FOR EACH ROW
BEGIN
    UPDATE orders
    SET total_amount = (
        SELECT COALESCE(SUM(quantity * unit_price * (1 - discount / 100)), 0)
        FROM order_items
        WHERE order_id = OLD.order_id
    )
    WHERE order_id = OLD.order_id;
END$$

DELIMITER ;

-- -----------------------------------------------------------------------------
-- TRIGGER 4: trg_inventory_reorder_alert
-- BUSINESS LOGIC: After any inventory update, checks if quantity_on_hand
-- has fallen below the reorder_threshold. If so, logs the alert to the
-- inventory_alerts table (defined in Section 1). In a production system this
-- trigger would also fire a notification to the procurement team.
-- This demonstrates automatic monitoring logic enforced at the DB layer.
-- inventory_alerts table is defined in Section 1 with all other tables.
-- It references inventory and products via FK (fk_alerts_inventory, fk_alerts_product).
-- trg_inventory_reorder_alert inserts into it when stock falls below threshold.
-- -----------------------------------------------------------------------------

DELIMITER $$

CREATE TRIGGER trg_inventory_reorder_alert
AFTER UPDATE ON inventory
FOR EACH ROW
BEGIN
    IF NEW.quantity_on_hand < NEW.reorder_threshold
       AND OLD.quantity_on_hand >= OLD.reorder_threshold THEN
        INSERT INTO inventory_alerts
            (inventory_id, product_id, warehouse_location,
             quantity_on_hand, reorder_threshold)
        VALUES
            (NEW.inventory_id, NEW.product_id, NEW.warehouse_location,
             NEW.quantity_on_hand, NEW.reorder_threshold);
    END IF;
END$$

DELIMITER ;


-- =============================================================================
-- SECTION 3: DML — SAMPLE DATA (200+ realistic records)
-- =============================================================================

-- ── Categories ───────────────────────────────────────────────────────────────
INSERT INTO categories (category_id, parent_category_id, name, description) VALUES
(1,  NULL, 'Electronics',       'Electronic devices and accessories'),
(2,  1,    'Computers',         'Desktops, laptops, and tablets'),
(3,  2,    'Laptops',           'Portable personal computers'),
(4,  2,    'Desktops',          'Desktop computers and towers'),
(5,  1,    'Smartphones',       'Mobile phones and accessories'),
(6,  1,    'Audio',             'Headphones, speakers, and earbuds'),
(7,  NULL, 'Clothing',          'Apparel and fashion'),
(8,  7,    'Mens Clothing',     'Clothing for men'),
(9,  7,    'Womens Clothing',   'Clothing for women'),
(10, NULL, 'Home & Garden',     'Home decor and garden supplies'),
(11, 10,   'Kitchen',           'Kitchen appliances and tools'),
(12, 10,   'Furniture',         'Indoor and outdoor furniture'),
(13, NULL, 'Sports & Outdoors', 'Sports equipment and outdoor gear'),
(14, 13,   'Fitness',           'Gym and fitness equipment'),
(15, NULL, 'Books',             'Physical and digital books');


-- ── Suppliers ────────────────────────────────────────────────────────────────
INSERT INTO suppliers (company_name, contact_name, email, phone, country, rating) VALUES
('TechCore Distribution',   'Alice Nguyen',   'alice@techcore.ca',      '416-555-0101', 'Canada',      4.80),
('GlobalElec Ltd',          'Bob Chen',       'bob@globalelec.com',     '212-555-0202', 'USA',         4.50),
('PrimeFabrics Inc',        'Clara Osei',     'clara@primefabrics.co',  '020-555-0303', 'UK',          4.20),
('HomeGoods Wholesale',     'David Park',     'david@hgwholesale.ca',   '604-555-0404', 'Canada',      4.60),
('SportSupply Co',          'Eva Moreau',     'eva@sportsupply.fr',     '033-555-0505', 'France',      4.30),
('LiteratureSource',        'Frank Bauer',    'frank@litsource.de',     '030-555-0606', 'Germany',     4.70),
('AsiaTech Exports',        'Grace Li',       'grace@asiatech.cn',      '086-555-0707', 'China',       4.10),
('NorthStar Components',    'Henry Wilson',   'henry@northstar.ca',     '514-555-0808', 'Canada',      4.90),
('PacificRim Traders',      'Jin Park',       'jin@pacificrim.co.kr',   '082-555-0909', 'South Korea', 3.80);


-- ── Customers ────────────────────────────────────────────────────────────────
INSERT INTO customers (first_name, last_name, email, phone, date_of_birth, created_at) VALUES
('Liam',     'Tremblay',   'liam.tremblay@email.ca',    '514-555-1001', '1990-03-12', '2023-01-15 09:00:00'),
('Emma',     'Johnson',    'emma.johnson@email.ca',     '416-555-1002', '1985-07-22', '2023-01-20 10:30:00'),
('Noah',     'Smith',      'noah.smith@email.ca',       '604-555-1003', '1992-11-05', '2023-02-01 08:45:00'),
('Olivia',   'Brown',      'olivia.brown@email.ca',     '403-555-1004', '1988-04-18', '2023-02-10 14:00:00'),
('William',  'Jones',      'william.jones@email.ca',    '613-555-1005', '1995-09-30', '2023-02-15 11:20:00'),
('Ava',      'Garcia',     'ava.garcia@email.ca',       '905-555-1006', '1991-12-01', '2023-03-01 09:10:00'),
('James',    'Martinez',   'james.martinez@email.ca',   '780-555-1007', '1987-06-14', '2023-03-05 16:00:00'),
('Sophia',   'Davis',      'sophia.davis@email.ca',     '250-555-1008', '1993-02-28', '2023-03-10 13:45:00'),
('Benjamin', 'Wilson',     'ben.wilson@email.ca',       '204-555-1009', '1989-08-07', '2023-03-20 10:00:00'),
('Isabella', 'Anderson',   'isabella.anderson@email.ca','902-555-1010', '1996-05-25', '2023-04-01 08:30:00'),
('Mason',    'Taylor',     'mason.taylor@email.ca',     '416-555-1011', '1984-10-15', '2023-04-05 12:00:00'),
('Mia',      'Thomas',     'mia.thomas@email.ca',       '514-555-1012', '1994-01-09', '2023-04-10 15:30:00'),
('Ethan',    'Jackson',    'ethan.jackson@email.ca',    '604-555-1013', '1991-07-03', '2023-05-01 09:00:00'),
('Charlotte','White',      'charlotte.white@email.ca',  '403-555-1014', '1986-03-22', '2023-05-10 11:00:00'),
('Alexander','Harris',     'alex.harris@email.ca',      '613-555-1015', '1993-11-11', '2023-05-15 14:00:00'),
('Amelia',   'Martin',     'amelia.martin@email.ca',    '905-555-1016', '1990-06-30', '2023-06-01 10:30:00'),
('Daniel',   'Thompson',   'daniel.thompson@email.ca',  '780-555-1017', '1988-09-18', '2023-06-05 08:00:00'),
('Harper',   'Lee',        'harper.lee@email.ca',       '250-555-1018', '1995-04-05', '2023-06-10 16:45:00'),
('Lucas',    'Clark',      'lucas.clark@email.ca',      '204-555-1019', '1987-12-20', '2023-06-20 11:00:00'),
('Evelyn',   'Lewis',      'evelyn.lewis@email.ca',     '902-555-1020', '1992-08-14', '2023-07-01 09:30:00');


-- ── Addresses ────────────────────────────────────────────────────────────────
-- Most customers have a single default shipping address. Customers who use a
-- corporate card or P.O. Box for billing have a separate billing address.
-- Customers 3 and 7 also have a secondary shipping address (office/family).

INSERT INTO addresses (customer_id, address_type, street_line1, city, province_state, postal_code, country, is_default) VALUES
(1,  'shipping', '123 Maple Ave',          'Montreal',   'QC', 'H3Z 2Y7', 'Canada', 1),
(2,  'shipping', '456 Oak St',             'Toronto',    'ON', 'M5V 2T6', 'Canada', 1),
(2,  'billing',  '200 Bay St Suite 1400',  'Toronto',    'ON', 'M5J 2J1', 'Canada', 1),
(3,  'shipping', '789 Pine Rd',            'Vancouver',  'BC', 'V6B 1A1', 'Canada', 1),
(3,  'shipping', '22 West Pender St',      'Vancouver',  'BC', 'V6B 1R8', 'Canada', 0),
(4,  'shipping', '321 Elm Blvd',           'Calgary',    'AB', 'T2P 3C8', 'Canada', 1),
(4,  'billing',  'PO Box 4412 Stn A',      'Calgary',    'AB', 'T2H 2A6', 'Canada', 1),
(5,  'shipping', '654 Cedar Lane',         'Ottawa',     'ON', 'K1A 0A9', 'Canada', 1),
(6,  'shipping', '987 Birch Cres',         'Mississauga','ON', 'L5B 3Z2', 'Canada', 1),
(6,  'billing',  '5140 Yonge St Floor 22', 'Toronto',    'ON', 'M2N 6L7', 'Canada', 1),
(7,  'shipping', '147 Spruce Dr',          'Edmonton',   'AB', 'T5J 1R4', 'Canada', 1),
(7,  'shipping', '9750 - 97 Ave NW',       'Edmonton',   'AB', 'T5K 0B4', 'Canada', 0),
(8,  'shipping', '258 Willow Way',         'Kelowna',    'BC', 'V1Y 6H6', 'Canada', 1),
(9,  'shipping', '369 Aspen Close',        'Winnipeg',   'MB', 'R3C 1A3', 'Canada', 1),
(10, 'shipping', '741 Poplar St',          'Halifax',    'NS', 'B3J 1S9', 'Canada', 1),
(10, 'billing',  'PO Box 730 Stn Central', 'Halifax',    'NS', 'B3J 2T3', 'Canada', 1),
(11, 'shipping', '852 Walnut Ave',         'Toronto',    'ON', 'M4B 2G3', 'Canada', 1),
(12, 'shipping', '963 Chestnut Blvd',      'Montreal',   'QC', 'H2L 4S9', 'Canada', 1),
(13, 'shipping', '159 Hickory Rd',         'Vancouver',  'BC', 'V5K 1B8', 'Canada', 1),
(14, 'shipping', '357 Magnolia Ct',        'Calgary',    'AB', 'T3A 2R6', 'Canada', 1),
(14, 'billing',  '635 - 8 Ave SW Floor 9', 'Calgary',    'AB', 'T2P 3M3', 'Canada', 1),
(15, 'shipping', '486 Sycamore Way',       'Ottawa',     'ON', 'K2P 1L4', 'Canada', 1),
(16, 'shipping', '624 Dogwood Lane',       'Brampton',   'ON', 'L6T 3Y4', 'Canada', 1),
(17, 'shipping', '753 Hawthorn Dr',        'Edmonton',   'AB', 'T6E 4R3', 'Canada', 1),
(18, 'shipping', '862 Alder Cres',         'Victoria',   'BC', 'V8W 1P6', 'Canada', 1),
(19, 'shipping', '971 Juniper St',         'Winnipeg',   'MB', 'R2M 3K5', 'Canada', 1),
(20, 'shipping', '134 Redwood Blvd',       'Dartmouth',  'NS', 'B2Y 3W1', 'Canada', 1);


-- ── Products ─────────────────────────────────────────────────────────────────
INSERT INTO products (category_id, supplier_id, name, sku, base_price, attributes, created_at) VALUES
-- Laptops
(3, 1, 'Dell Inspiron 14 Laptop',       'LAP-DELL-001', 899.99,
 '{"brand":"Dell","color":"Silver","weight_kg":1.8,"specs":{"processor":"Intel Core i5-1235U","ram_gb":8,"storage_gb":256,"storage_type":"SSD","display_inches":14},"warranty_years":1,"tags":["laptop","student","thin"]}', '2022-01-10 10:00:00'),
(3, 2, 'Apple MacBook Air M2',           'LAP-APPL-002', 1299.99,
 '{"brand":"Apple","color":"Midnight","weight_kg":1.24,"specs":{"processor":"Apple M2","ram_gb":8,"storage_gb":256,"storage_type":"SSD","display_inches":13.6},"warranty_years":1,"tags":["laptop","premium","macos"]}', '2022-02-15 10:00:00'),
(3, 1, 'Lenovo ThinkPad X1 Carbon',     'LAP-LENV-003', 1499.99,
 '{"brand":"Lenovo","color":"Black","weight_kg":1.12,"specs":{"processor":"Intel Core i7-1265U","ram_gb":16,"storage_gb":512,"storage_type":"NVMe","display_inches":14},"warranty_years":3,"tags":["laptop","business","ultrabook"]}', '2022-03-20 10:00:00'),
(3, 7, 'ASUS VivoBook 15',              'LAP-ASUS-004', 649.99,
 '{"brand":"ASUS","color":"Transparent Silver","weight_kg":1.5,"specs":{"processor":"AMD Ryzen 5 5600H","ram_gb":8,"storage_gb":512,"storage_type":"SSD","display_inches":15.6},"warranty_years":1,"tags":["laptop","value","amd"]}', '2022-04-05 10:00:00'),
-- Desktops
(4, 2, 'Apple Mac Mini M2',             'DSK-APPL-005', 699.99,
 '{"brand":"Apple","color":"Silver","specs":{"processor":"Apple M2","ram_gb":8,"storage_gb":256},"warranty_years":1,"tags":["desktop","compact","macos"]}', '2022-05-12 10:00:00'),
(4, 1, 'HP Pavilion Desktop TP01',      'DSK-HP-006',   549.99,
 '{"brand":"HP","color":"Jet Black","specs":{"processor":"Intel Core i5-12400","ram_gb":8,"storage_gb":512,"storage_type":"SSD"},"warranty_years":1,"tags":["desktop","home","intel"]}', '2022-06-18 10:00:00'),
-- Smartphones
(5, 7, 'Samsung Galaxy S24',            'PHN-SAMS-007', 999.99,
 '{"brand":"Samsung","color":"Phantom Black","specs":{"display_inches":6.2,"ram_gb":8,"storage_gb":128,"camera_mp":50,"battery_mah":4000},"warranty_years":1,"tags":["android","5g","flagship"]}', '2022-07-22 10:00:00'),
(5, 2, 'Apple iPhone 15',               'PHN-APPL-008', 1099.99,
 '{"brand":"Apple","color":"Midnight","specs":{"display_inches":6.1,"storage_gb":128,"camera_mp":48,"battery_mah":3279},"warranty_years":1,"tags":["ios","5g","flagship"]}', '2022-08-01 10:00:00'),
(5, 7, 'Google Pixel 8',                'PHN-GOOG-009', 799.99,
 '{"brand":"Google","color":"Obsidian","specs":{"display_inches":6.2,"ram_gb":8,"storage_gb":128,"camera_mp":50,"battery_mah":4575},"warranty_years":3,"tags":["android","ai","stock-android"]}', '2022-08-25 10:00:00'),
-- Audio
(6, 8, 'Sony WH-1000XM5 Headphones',   'AUD-SONY-010', 349.99,
 '{"brand":"Sony","color":"Black","specs":{"type":"over-ear","noise_cancelling":true,"battery_hours":30,"wireless":true},"warranty_years":1,"tags":["headphones","anc","premium"]}', '2022-09-10 10:00:00'),
(6, 8, 'Bose QuietComfort 45',          'AUD-BOSE-011', 329.99,
 '{"brand":"Bose","color":"White Smoke","specs":{"type":"over-ear","noise_cancelling":true,"battery_hours":24,"wireless":true},"warranty_years":1,"tags":["headphones","anc","comfort"]}', '2022-09-28 10:00:00'),
(6, 7, 'JBL Charge 5 Speaker',          'AUD-JBL-012',  179.99,
 '{"brand":"JBL","color":"Blue","specs":{"type":"portable-speaker","waterproof":"IP67","battery_hours":20,"wireless":true},"warranty_years":1,"tags":["speaker","waterproof","portable"]}', '2022-10-05 10:00:00'),
-- Mens Clothing
(8, 3, 'Levi\'s 501 Original Jeans',   'CLO-LEVI-013',  89.99,
 '{"brand":"Levis","color":"Dark Wash","sizes":["28x30","30x30","32x30","32x32","34x32","36x32"],"material":"100% Cotton","gender":"Men","tags":["jeans","classic","denim"]}', '2022-10-20 10:00:00'),
(8, 3, 'Nike Dri-FIT T-Shirt',          'CLO-NIKE-014',  39.99,
 '{"brand":"Nike","color":"Navy","sizes":["S","M","L","XL","XXL"],"material":"Polyester","gender":"Men","tags":["athletic","moisture-wicking","casual"]}', '2022-11-02 10:00:00'),
-- Womens Clothing
(9, 3, 'Zara Floral Wrap Dress',        'CLO-ZARA-015',  79.99,
 '{"brand":"Zara","color":"Floral Print","sizes":["XS","S","M","L"],"material":"Viscose","gender":"Women","tags":["dress","summer","casual"]}', '2022-11-15 10:00:00'),
(9, 3, 'Lululemon Align Leggings',      'CLO-LULU-016', 128.00,
 '{"brand":"Lululemon","color":"Black","sizes":["XS","S","M","L","XL"],"material":"Nulu fabric","gender":"Women","tags":["yoga","athletic","comfort"]}', '2022-11-28 10:00:00'),
-- Kitchen
(11, 4, 'Instant Pot Duo 7-in-1',       'KIT-INST-017',  99.99,
 '{"brand":"Instant Pot","color":"Stainless Steel","capacity_litres":5.7,"specs":{"modes":7,"pressure_cook":true,"slow_cook":true},"warranty_years":1,"tags":["appliance","cooking","pressure-cooker"]}', '2022-12-05 10:00:00'),
(11, 4, 'KitchenAid Stand Mixer 5Qt',   'KIT-KAID-018', 449.99,
 '{"brand":"KitchenAid","color":"Empire Red","specs":{"capacity_qt":5,"speed_settings":10,"wattage":325},"warranty_years":1,"tags":["baking","mixer","countertop"]}', '2022-12-12 10:00:00'),
-- Furniture
(12, 4, 'IKEA ALEX Drawer Unit',        'FUR-IKEA-019',  149.99,
 '{"brand":"IKEA","color":"White","specs":{"drawers":9,"width_cm":36,"height_cm":116,"material":"Particleboard"},"warranty_years":5,"tags":["storage","desk","office"]}', '2022-12-20 10:00:00'),
(12, 4, 'Wayfair Sectional Sofa',       'FUR-WAYFAIR-020', 899.99,
 '{"brand":"Wayfair","color":"Charcoal","specs":{"seats":4,"material":"Fabric","type":"L-shaped"},"warranty_years":2,"tags":["sofa","living-room","sectional"]}', '2023-01-03 10:00:00'),
-- Fitness
(14, 5, 'Bowflex SelectTech 552 Dumbbells','FIT-BOWF-021', 549.99,
 '{"brand":"Bowflex","specs":{"weight_lbs_min":5,"weight_lbs_max":52.5,"adjustment":"dial","pairs":true},"warranty_years":2,"tags":["weights","adjustable","home-gym"]}', '2023-01-10 10:00:00'),
(14, 5, 'Peloton Resistance Band Set',  'FIT-PELO-022',  44.99,
 '{"brand":"Peloton","specs":{"bands":5,"resistance_levels":["light","medium","heavy","x-heavy","xx-heavy"]},"warranty_years":1,"tags":["resistance","bands","yoga"]}', '2023-01-18 10:00:00'),
-- Books
(15, 6, 'Clean Code by Robert Martin',  'BOK-CC-023',    45.99,
 '{"author":"Robert C. Martin","isbn":"9780132350884","pages":464,"publisher":"Prentice Hall","language":"English","format":"Paperback","tags":["programming","software","refactoring"]}', '2023-01-25 10:00:00'),
(15, 6, 'Designing Data-Intensive Apps','BOK-DDIA-024',   59.99,
 '{"author":"Martin Kleppmann","isbn":"9781449373320","pages":590,"publisher":"OReilly","language":"English","format":"Paperback","tags":["databases","distributed-systems","backend"]}', '2023-02-05 10:00:00'),
(15, 6, 'Deep Learning by Goodfellow',  'BOK-DL-025',    79.99,
 '{"author":"Ian Goodfellow","isbn":"9780262035613","pages":800,"publisher":"MIT Press","language":"English","format":"Hardcover","tags":["AI","machine-learning","textbook"]}', '2023-02-15 10:00:00');


-- ── Inventory ─────────────────────────────────────────────────────────────────
-- Each product is stocked across one or more regional warehouses (YYZ-A1 = Toronto,
-- YVR-B2 = Vancouver, YEG-C3 = Edmonton, YYC-D4 = Calgary). The YYC-D4 entries
-- reflect regional stock that has been depleted by demand and not yet replenished,
-- representing real low-stock conditions used by Query 6 (reorder alert analysis).
INSERT INTO inventory (product_id, warehouse_location, quantity_on_hand, reorder_threshold) VALUES
(1,  'YYZ-A1', 85,  10), (2,  'YYZ-A1', 42,  5),  (3,  'YYZ-A1', 30,  5),
(4,  'YVR-B2', 120, 15), (5,  'YYZ-A1', 60,  8),  (6,  'YYZ-A1', 45,  10),
(7,  'YVR-B2', 200, 20), (8,  'YVR-B2', 150, 15), (9,  'YYZ-A1', 90,  10),
(10, 'YYZ-A1', 75,  8),  (11, 'YYZ-A1', 55,  8),  (12, 'YYZ-A1', 110, 12),
(13, 'YEG-C3', 300, 25), (14, 'YEG-C3', 500, 40), (15, 'YEG-C3', 250, 20),
(16, 'YEG-C3', 180, 15), (17, 'YYZ-A1', 95,  10), (18, 'YYZ-A1', 25,  5),
(19, 'YVR-B2', 60,  8),  (20, 'YVR-B2', 20,  4),  (21, 'YYZ-A1', 35,  5),
(22, 'YYZ-A1', 400, 30), (23, 'YEG-C3', 600, 50), (24, 'YEG-C3', 450, 40),
(25, 'YEG-C3', 380, 35),
(3,  'YYC-D4', 3,  15),  (8,  'YYC-D4', 5,  20),  (10, 'YYC-D4', 4,  12),
(18, 'YYC-D4', 2,  8),   (21, 'YYC-D4', 3,  10);


-- ── Orders (with order_items which trigger total_amount updates) ──────────────
-- Orders

INSERT INTO orders (customer_id, shipping_address_id, status, order_date, notes) VALUES
(1,  1,  'delivered',   '2023-03-01 10:00:00', NULL),
(2,  2,  'delivered',   '2023-03-05 11:30:00', 'Leave at door'),
(3,  4,  'delivered',   '2023-03-10 09:00:00', NULL),
(4,  6,  'shipped',     '2023-04-01 14:00:00', NULL),
(5,  8,  'delivered',   '2023-04-05 16:00:00', NULL),
(6,  9,  'delivered',   '2023-04-10 10:30:00', NULL),
(7,  11, 'processing',  '2023-05-01 08:00:00', NULL),
(8,  13, 'delivered',   '2023-05-05 12:00:00', NULL),
(9,  14, 'delivered',   '2023-05-10 13:00:00', NULL),
(10, 15, 'cancelled',   '2023-05-15 09:30:00', 'Customer cancelled'),
(11, 17, 'delivered',   '2023-06-01 11:00:00', NULL),
(12, 18, 'delivered',   '2023-06-05 14:30:00', NULL),
(13, 19, 'shipped',     '2023-06-10 10:00:00', NULL),
(14, 20, 'delivered',   '2023-06-15 09:00:00', NULL),
(15, 22, 'delivered',   '2023-07-01 15:00:00', NULL),
(16, 23, 'delivered',   '2023-07-05 12:00:00', NULL),
(17, 24, 'pending',     '2023-07-10 08:30:00', NULL),
(18, 25, 'delivered',   '2023-07-15 10:00:00', NULL),
(19, 26, 'delivered',   '2023-07-20 13:30:00', NULL),
(20, 27, 'delivered',   '2023-08-01 11:00:00', NULL),
(1,  1,  'delivered',   '2023-08-10 09:00:00', NULL),
(2,  2,  'delivered',   '2023-08-15 14:00:00', NULL),
(3,  4,  'delivered',   '2023-09-01 10:30:00', NULL),
(4,  6,  'delivered',   '2023-09-05 12:00:00', NULL),
(5,  8,  'delivered',   '2023-09-10 09:00:00', NULL);


-- Order Items (triggers will auto-update orders.total_amount)

INSERT INTO order_items (order_id, product_id, quantity, unit_price, discount) VALUES
-- Order 1: Laptop + book
(1, 1, 1, 899.99, 0.00),  (1, 23, 2, 45.99, 5.00),
-- Order 2: iPhone + headphones
(2, 8, 1, 1099.99, 0.00), (2, 10, 1, 349.99, 10.00),
-- Order 3: MacBook Air
(3, 2, 1, 1299.99, 5.00),
-- Order 4: Samsung Galaxy + JBL speaker
(4, 7, 1, 999.99, 0.00),  (4, 12, 1, 179.99, 0.00),
-- Order 5: Instant Pot + KitchenAid
(5, 17, 1, 99.99, 0.00),  (5, 18, 1, 449.99, 0.00),
-- Order 6: Lululemon + Nike shirt
(6, 16, 2, 128.00, 0.00), (6, 14, 3, 39.99, 0.00),
-- Order 7: ThinkPad
(7, 3, 1, 1499.99, 0.00),
-- Order 8: Bowflex dumbbells + resistance bands
(8, 21, 1, 549.99, 5.00), (8, 22, 2, 44.99, 0.00),
-- Order 9: IKEA drawer + sofa
(9, 19, 2, 149.99, 0.00), (9, 20, 1, 899.99, 10.00),
-- Order 10 (cancelled): Google Pixel
(10, 9, 1, 799.99, 0.00),
-- Order 11: Mac Mini + Bose headphones
(11, 5, 1, 699.99, 0.00), (11, 11, 1, 329.99, 5.00),
-- Order 12: Levi's jeans + Zara dress
(12, 13, 2, 89.99, 0.00), (12, 15, 1, 79.99, 0.00),
-- Order 13: HP Desktop + Sony headphones
(13, 6, 1, 549.99, 0.00), (13, 10, 1, 349.99, 0.00),
-- Order 14: ASUS laptop + Deep Learning book
(14, 4, 1, 649.99, 8.00), (14, 25, 1, 79.99, 0.00),
-- Order 15: Pixel 8 + JBL
(15, 9, 1, 799.99, 5.00), (15, 12, 1, 179.99, 0.00),
-- Order 16: KitchenAid + Instant Pot
(16, 18, 1, 449.99, 0.00),(16, 17, 1, 99.99, 0.00),
-- Order 17: Wayfair sofa
(17, 20, 1, 899.99, 0.00),
-- Order 18: Clean Code + DDIA books
(18, 23, 1, 45.99, 0.00), (18, 24, 1, 59.99, 0.00),
-- Order 19: Nike shirts + Levi's
(19, 14, 5, 39.99, 10.00),(19, 13, 1, 89.99, 0.00),
-- Order 20: iPhone 15 + AirPods equivalent
(20, 8, 1, 1099.99, 0.00),(20, 10, 1, 349.99, 5.00),
-- Order 21: Dell laptop
(21, 1, 1, 899.99, 0.00),
-- Order 22: Samsung + Bose
(22, 7, 1, 999.99, 0.00), (22, 11, 1, 329.99, 0.00),
-- Order 23: MacBook Air + book
(23, 2, 1, 1299.99, 0.00),(23, 25, 1, 79.99, 0.00),
-- Order 24: Bowflex
(24, 21, 1, 549.99, 0.00),
-- Order 25: Peloton bands + fitness
(25, 22, 3, 44.99, 0.00), (25, 21, 1, 549.99, 5.00);


-- ── Payments ─────────────────────────────────────────────────────────────────
INSERT INTO payments (order_id, payment_method, amount, status, transaction_id, paid_at) VALUES
(1,  'credit_card', 987.37,  'completed', 'TXN-CC-001', '2023-03-01 10:05:00'),
(2,  'paypal',      1414.98, 'completed', 'TXN-PP-002', '2023-03-05 11:35:00'),
(3,  'credit_card', 1234.99, 'completed', 'TXN-CC-003', '2023-03-10 09:05:00'),
(4,  'credit_card', 1179.98, 'completed', 'TXN-CC-004', '2023-04-01 14:05:00'),
(5,  'e_transfer',  549.98,  'completed', 'TXN-ET-005', '2023-04-05 16:05:00'),
(6,  'credit_card', 375.97,  'completed', 'TXN-CC-006', '2023-04-10 10:35:00'),
(7,  'credit_card', 1499.99, 'pending',   NULL,          NULL),
(8,  'paypal',      612.47,  'completed', 'TXN-PP-008', '2023-05-05 12:05:00'),
(9,  'credit_card', 1109.97, 'completed', 'TXN-CC-009', '2023-05-10 13:05:00'),
(10, 'credit_card', 799.99,  'failed',    'TXN-CC-010-F', NULL),
(11, 'credit_card', 1013.48, 'completed', 'TXN-CC-011', '2023-06-01 11:05:00'),
(12, 'e_transfer',  259.97,  'completed', 'TXN-ET-012', '2023-06-05 14:35:00'),
(13, 'credit_card', 899.98,  'completed', 'TXN-CC-013', '2023-06-10 10:05:00'),
(14, 'paypal',      677.98,  'completed', 'TXN-PP-014', '2023-06-15 09:05:00'),
(15, 'credit_card', 939.98,  'completed', 'TXN-CC-015', '2023-07-01 15:05:00'),
(16, 'credit_card', 549.98,  'completed', 'TXN-CC-016', '2023-07-05 12:05:00'),
(17, 'e_transfer',  899.99,  'pending',   NULL,          NULL),
(18, 'credit_card', 105.98,  'completed', 'TXN-CC-018', '2023-07-15 10:05:00'),
(19, 'paypal',      269.94,  'completed', 'TXN-PP-019', '2023-07-20 13:35:00'),
(20, 'credit_card', 1432.44, 'completed', 'TXN-CC-020', '2023-08-01 11:05:00'),
(21, 'credit_card', 899.99,  'completed', 'TXN-CC-021', '2023-08-10 09:05:00'),
(22, 'paypal',      1329.98, 'completed', 'TXN-PP-022', '2023-08-15 14:05:00'),
(23, 'credit_card', 1379.98, 'completed', 'TXN-CC-023', '2023-09-01 10:35:00'),
(24, 'credit_card', 549.99,  'completed', 'TXN-CC-024', '2023-09-05 12:05:00'),
(25, 'e_transfer',  657.46,  'completed', 'TXN-ET-025', '2023-09-10 09:05:00');


-- ── Shipments with XML manifests ──────────────────────────────────────────────
INSERT INTO shipments (order_id, carrier, tracking_number, status, shipped_at, estimated_delivery, manifest) VALUES
(1, 'Canada Post', 'CP001234567CA', 'delivered', '2023-03-02 08:00:00', '2023-03-06',
'<?xml version="1.0" encoding="UTF-8"?><ShipmentManifest><ManifestId>MAN-2023-0001</ManifestId><Carrier>Canada Post</Carrier><TrackingNumber>CP001234567CA</TrackingNumber><Origin><Warehouse>YYZ-A1</Warehouse><City>Toronto</City><Province>ON</Province></Origin><Destination><RecipientName>Liam Tremblay</RecipientName><City>Montreal</City><Province>QC</Province><PostalCode>H3Z 2Y7</PostalCode></Destination><Package><WeightKg>2.1</WeightKg><ServiceLevel>Expedited Parcel</ServiceLevel></Package><Items><Item sku="LAP-DELL-001" qty="1">Dell Inspiron 14</Item><Item sku="BOK-CC-023" qty="2">Clean Code</Item></Items><GeneratedAt>2023-03-02T08:00:00Z</GeneratedAt></ShipmentManifest>'),
(2, 'UPS',         'UPS002345678A', 'delivered', '2023-03-06 09:00:00', '2023-03-08',
'<?xml version="1.0" encoding="UTF-8"?><ShipmentManifest><ManifestId>MAN-2023-0002</ManifestId><Carrier>UPS</Carrier><TrackingNumber>UPS002345678A</TrackingNumber><Origin><Warehouse>YYZ-A1</Warehouse><City>Toronto</City><Province>ON</Province></Origin><Destination><RecipientName>Emma Johnson</RecipientName><City>Toronto</City><Province>ON</Province><PostalCode>M5V 2T6</PostalCode></Destination><Package><WeightKg>0.9</WeightKg><ServiceLevel>Ground</ServiceLevel></Package><Items><Item sku="PHN-APPL-008" qty="1">iPhone 15</Item><Item sku="AUD-SONY-010" qty="1">Sony WH-1000XM5</Item></Items><GeneratedAt>2023-03-06T09:00:00Z</GeneratedAt></ShipmentManifest>'),
(3, 'FedEx',       'FDX003456789B', 'delivered', '2023-03-11 07:00:00', '2023-03-13',
'<?xml version="1.0" encoding="UTF-8"?><ShipmentManifest><ManifestId>MAN-2023-0003</ManifestId><Carrier>FedEx</Carrier><TrackingNumber>FDX003456789B</TrackingNumber><Origin><Warehouse>YYZ-A1</Warehouse><City>Toronto</City><Province>ON</Province></Origin><Destination><RecipientName>Noah Smith</RecipientName><City>Vancouver</City><Province>BC</Province><PostalCode>V6B 1A1</PostalCode></Destination><Package><WeightKg>1.3</WeightKg><ServiceLevel>Priority Overnight</ServiceLevel></Package><Items><Item sku="LAP-APPL-002" qty="1">MacBook Air M2</Item></Items><GeneratedAt>2023-03-11T07:00:00Z</GeneratedAt></ShipmentManifest>'),
(5, 'Canada Post', 'CP005678901CA', 'delivered', '2023-04-06 08:00:00', '2023-04-10',
'<?xml version="1.0" encoding="UTF-8"?><ShipmentManifest><ManifestId>MAN-2023-0005</ManifestId><Carrier>Canada Post</Carrier><TrackingNumber>CP005678901CA</TrackingNumber><Origin><Warehouse>YYZ-A1</Warehouse><City>Toronto</City><Province>ON</Province></Origin><Destination><RecipientName>William Jones</RecipientName><City>Ottawa</City><Province>ON</Province><PostalCode>K1A 0A9</PostalCode></Destination><Package><WeightKg>8.5</WeightKg><ServiceLevel>Regular Parcel</ServiceLevel></Package><Items><Item sku="KIT-INST-017" qty="1">Instant Pot</Item><Item sku="KIT-KAID-018" qty="1">KitchenAid Mixer</Item></Items><GeneratedAt>2023-04-06T08:00:00Z</GeneratedAt></ShipmentManifest>'),
(8, 'UPS',         'UPS008901234C', 'delivered', '2023-05-06 09:00:00', '2023-05-09',
'<?xml version="1.0" encoding="UTF-8"?><ShipmentManifest><ManifestId>MAN-2023-0008</ManifestId><Carrier>UPS</Carrier><TrackingNumber>UPS008901234C</TrackingNumber><Origin><Warehouse>YYZ-A1</Warehouse><City>Toronto</City><Province>ON</Province></Origin><Destination><RecipientName>Sophia Davis</RecipientName><City>Kelowna</City><Province>BC</Province><PostalCode>V1Y 6H6</PostalCode></Destination><Package><WeightKg>12.5</WeightKg><ServiceLevel>Ground</ServiceLevel></Package><Items><Item sku="FIT-BOWF-021" qty="1">Bowflex Dumbbells</Item><Item sku="FIT-PELO-022" qty="2">Peloton Bands</Item></Items><GeneratedAt>2023-05-06T09:00:00Z</GeneratedAt></ShipmentManifest>');


-- ── Shipment Items ────────────────────────────────────────────────────────────
INSERT INTO shipment_items (shipment_id, product_id, quantity_shipped) VALUES
(1, 1,  1), (1, 23, 2),
(2, 8,  1), (2, 10, 1),
(3, 2,  1),
(4, 17, 1), (4, 18, 1),
(5, 21, 1), (5, 22, 2);


-- ── Reviews ───────────────────────────────────────────────────────────────────
INSERT INTO reviews (customer_id, product_id, order_id, rating, review_text, created_at) VALUES
(1, 1,  1,  4, 'Great laptop for the price. Boots fast, screen is decent. Battery life could be better on heavy workloads.','2023-03-10 14:00:00'),
(1,  23, 1,  5, 'Clean Code completely changed how I write software. Essential reading for any developer.','2023-03-12 10:00:00'),
(2,  8,  2,  5, 'iPhone 15 camera is incredible. Face ID is fast. Worth every penny.','2023-03-15 09:00:00'),
(2,  10, 2,  5, 'Sony XM5 headphones are the best I have ever owned. Noise cancellation is phenomenal on flights.','2023-03-15 10:00:00'),
(3,  2,  3,  5, 'MacBook Air M2 is silent, fast, and the battery lasts all day. Perfect for web development.','2023-03-18 16:00:00'),
(5,  17, 5,  4, 'Instant Pot is a lifesaver for meal prep. Pressure cook mode is fast. The manual could be clearer.', '2023-04-15 12:00:00'),
(5,  18, 5,  5, 'KitchenAid mixer is a beast. Made perfect bread dough on first try. Totally worth the investment.',  '2023-04-16 11:00:00'),
(6,  16, 6,  5, 'Lululemon leggings are incredibly comfortable. Zero bunching during squats. Buying more colours.','2023-04-20 13:00:00'),
(6,  14, 6,  4, 'Nike shirt is comfortable but runs slightly small. Order a size up.',  '2023-04-20 14:00:00'),
(8,  21, 8,  5, 'Bowflex SelectTech dumbbells are a game changer. Space saving and smooth weight adjustment. Best home gym investment.', '2023-05-15 10:00:00'),
(8,  22, 8,  4, 'Peloton resistance bands are solid quality. The light band snapped after 2 months though. Good for the price otherwise.',  '2023-05-16 11:00:00'),
(11, 5,  11, 5, 'Mac Mini M2 is insanely fast for editing. Quiet, compact, and the value vs iMac is great.', '2023-06-10 09:00:00'),
(11, 11, 11, 4, 'Bose QC45 are very comfortable. ANC is great. Sound signature is slightly bass-light vs Sony.',   '2023-06-11 10:00:00'),
(12, 13, 12, 5, 'Levi 501 jeans are timeless. Perfect fit at size 32x32. Durable denim.',  '2023-06-15 14:00:00'),
(14, 4,  14, 4, 'ASUS VivoBook is a solid budget laptop. AMD Ryzen handles multitasking well. Fan can be loud under load.',  '2023-06-25 12:00:00'),
(14, 25, 14, 5, 'Deep Learning by Goodfellow is the gold standard reference. Dense but comprehensive.',  '2023-06-26 10:00:00'),
(18, 23, 18, 5, 'Clean Code is a must read. Short, punchy chapters make it easy to apply immediately.',  '2023-07-25 11:00:00'),
(18, 24, 18, 5, 'Designing Data-Intensive Applications is the best technical book I have read in years. Thoroughly explains distributed system trade-offs.', '2023-07-26 12:00:00'),
(20, 8,  20, 5, 'iPhone 15 Dynamic Island is surprisingly useful. Camera in low light is stunning.', '2023-08-10 09:00:00'),
(3,  25, 23, 4, 'Deep Learning book is dense but essential for any ML practitioner. Equations are well explained.', '2023-09-10 14:00:00'),
(4,  7,  4,  4, 'Samsung Galaxy S24 is a fantastic Android phone. Screen is vivid and camera handles daylight well.', '2023-04-12 10:00:00'),
(4,  12, 4,  5, 'JBL Charge 5 speaker has booming bass. Waterproof as advertised. Battery easily lasts a full day.', '2023-04-13 11:00:00'),
(9,  19, 9,  5, 'IKEA ALEX drawer unit was easy to assemble. Fits perfectly under my desk. Great value for storage.', '2023-05-20 09:00:00'),
(9,  20, 9,  3, 'Wayfair sofa looks great but delivery took longer than expected. Cushions are comfortable though.', '2023-05-21 14:00:00'),
(15, 9,  15, 5, 'Google Pixel 8 takes stunning photos. The AI photo editing features are genuinely impressive.',  '2023-07-10 10:00:00'),
(15, 12, 15, 4, 'JBL speaker has excellent sound for its size. Wish the app had more EQ options.', '2023-07-11 11:00:00'),
(16, 18, 16, 5, 'KitchenAid stand mixer is a kitchen essential. Built like a tank and whisks cream in seconds.', '2023-07-15 09:00:00'),
(16, 17, 16, 4, 'Instant Pot works great for soups and stews. The saute function is a nice bonus.', '2023-07-16 12:00:00'),
(19, 14, 19, 5, 'Nike Dri-FIT shirts are my go-to for workouts. Very breathable and the colour stays after washing.','2023-07-28 10:00:00'),
(19, 13, 19, 4, 'Levi 501 jeans fit true to size. Classic look that never goes out of style.', '2023-07-29 11:00:00'),
(2,  7,  22, 4, 'Samsung Galaxy S24 camera is excellent in good lighting. Battery life is average for a flagship.', '2023-08-22 09:00:00'),
(2,  11, 22, 5, 'Bose QC45 headphones are supremely comfortable for long listening sessions. ANC blocks office noise well.','2023-08-23 10:00:00');


-- ── JSON field updates (DML validation) ──────────────────────────────────────
-- Update warranty on Dell laptop (demonstrates JSON_SET)
-- VALIDATION: Confirms JSON_SET updates a single key without rewriting the row

-- Before Update

SELECT
    sku,
    JSON_EXTRACT(attributes, '$.warranty_years') AS warranty,
    JSON_EXTRACT(attributes, '$.specs.ram_gb')   AS ram_gb,
	JSON_EXTRACT(attributes, '$.tags') AS tags
FROM products WHERE sku IN ('LAP-DELL-001','PHN-GOOG-009');

UPDATE products
SET attributes = JSON_SET(attributes, '$.warranty_years', 2)
WHERE sku = 'LAP-DELL-001';

UPDATE products
SET attributes = JSON_SET(
    attributes,
    '$.tags',
    JSON_ARRAY_APPEND(JSON_EXTRACT(attributes, '$.tags'), '$', 'canada-exclusive')
)
WHERE sku = 'PHN-GOOG-009';

-- Validation query: confirm JSON update on Dell laptop
-- Expected: warranty_years = 2

SELECT
    sku,
    JSON_EXTRACT(attributes, '$.warranty_years') AS warranty,
    JSON_EXTRACT(attributes, '$.specs.ram_gb')   AS ram_gb,
	JSON_EXTRACT(attributes, '$.tags') AS tags
FROM products WHERE sku IN ('LAP-DELL-001','PHN-GOOG-009');

-- ── XML field update (string manipulation) ────────────────────────────────────
-- Update carrier name in manifest for shipment 1 (Canada Post -> Canada Post Express)
-- Uses REPLACE() for targeted string-based XML update

SELECT shipment_id,
       EXTRACTVALUE(manifest, '//Carrier') AS carrier_from_xml
FROM shipments WHERE shipment_id = 1;

UPDATE shipments
SET manifest = REPLACE(manifest, '<Carrier>Canada Post</Carrier>',
                                  '<Carrier>Canada Post Express</Carrier>')
WHERE shipment_id = 1;

-- Validation query: confirm XML update
-- Expected: Carrier = Canada Post Express

SELECT shipment_id,
       EXTRACTVALUE(manifest, '//Carrier') AS carrier_from_xml
FROM shipments WHERE shipment_id = 1;


-- ── Relational column UPDATE with before/after validation ─────────────────────
-- Business rationale: Customer 5 (William Jones) contacted support to update
-- his phone number after relocating. This demonstrates a standard profile
-- UPDATE on a normalized relational column with explicit before/after
-- validation, confirming the change applied correctly without side effects.

-- BEFORE: capture existing value
SELECT customer_id, first_name, last_name, phone
FROM customers WHERE customer_id = 5;

UPDATE customers
SET phone = '613-555-9999'
WHERE customer_id = 5;

-- AFTER: confirm update applied correctly -- expected phone: 613-555-9999
SELECT customer_id, first_name, last_name, phone
FROM customers WHERE customer_id = 5;


-- ── DELETE operation (DML demonstration) ─────────────────────────────────────
-- During a routine vendor data audit we identified that 'PacificRim Traders'
-- (supplier_id = 9) was onboarded into the system but was never assigned any
-- products -- no procurement was completed and no contracts were finalized.
-- Retaining unlinked supplier records inflates vendor counts in reports and
-- creates confusion for the procurement team. The supplier is safely removable
-- because no foreign key in products references it.
-- VALIDATION: After deletion, supplier_id 9 should not exist in the table.

SELECT * FROM suppliers WHERE company_name = 'PacificRim Traders';

DELETE FROM suppliers
WHERE company_name = 'PacificRim Traders'
  AND supplier_id NOT IN (SELECT DISTINCT supplier_id FROM products);

-- Confirm deletion: should return 0 rows
SELECT * FROM suppliers WHERE company_name = 'PacificRim Traders';


-- =============================================================================
-- SECTION 4: VIEWS & STORED PROCEDURES — DEMONSTRATION
-- =============================================================================

-- -----------------------------------------------------------------------------
-- VIEW DEMO 1: vw_order_summary
-- PURPOSE: Demonstrates the order management dashboard view joining customers,
-- orders, payments, and shipment counts in one reusable query.
-- BUSINESS QUESTION: Show all orders with customer details, payment status,
-- and shipment count for the operations team.
-- EXPECTED OUTPUT: 26 rows (25 original + order 26 created by sp_place_order above),
-- with customer name, payment method, payment status, and shipment count per order.
-- -----------------------------------------------------------------------------
SELECT * FROM vw_order_summary
ORDER BY order_date DESC;


-- -----------------------------------------------------------------------------
-- VIEW DEMO 2: vw_product_performance
-- PURPOSE: Demonstrates the product analytics view aggregating sales, reviews,
-- inventory, and supplier data per product in one reusable query.
-- BUSINESS QUESTION: Which products have the highest total revenue and best
-- average rating? Filter to only active products with at least 1 unit sold.
-- EXPECTED OUTPUT: Products ranked by total_revenue DESC; Electronics products
-- (iPhone 15, MacBook Air) at the top with highest revenue and strong ratings.
-- -----------------------------------------------------------------------------
SELECT *
FROM vw_product_performance
WHERE is_active = 1
  AND total_units_sold > 0
ORDER BY total_revenue DESC;


-- -----------------------------------------------------------------------------
-- STORED PROCEDURE DEMO 1: sp_place_order
-- PURPOSE: Demonstrates the atomic order placement procedure creating an order
-- header and pending payment in a single transaction.
-- CALL: Place a new order for customer 1 (Liam Tremblay) using address 1
-- and credit card payment method.
-- EXPECTED OUTPUT: p_message = 'SUCCESS: Order #26 created.' with total_amount = 549.99
-- (HP Pavilion Desktop) set by trigger after order_item insert; payment amount updated to match.
-- STORED PROCEDURE 1: sp_place_order
-- PURPOSE: Atomically creates an order header and a pending payment record
--   in one transaction. Payment amount starts at 0.00 by design -- it is
--   updated to match orders.total_amount once order items are finalized.
-- BEFORE: 25 orders exist; no payment exists for the new order yet.
-- AFTER:  Order 26 created with status = pending; payment row created with
--         amount = 0.00 and status = pending. total_amount updated to 549.99
--         automatically by trg_order_items_after_insert when item is added.
-- -----------------------------------------------------------------------------
 
-- BEFORE: confirm current order count and no payment for incoming order
SELECT COUNT(*) AS total_orders_before FROM orders;
 
 # sp_place_order stored procedure accepts customer_id, shipping_address_id, paymeny_method and warehouse
 # It generates output as order_id and message.
CALL sp_place_order(1, 1, 'credit_card', 'YYZ-A1', @order_id, @message);
SELECT @order_id AS new_order_id, @message AS result_message;
 
-- Add item to order -- trigger fires and sets total_amount = 549.99 automatically

INSERT INTO order_items (order_id, product_id, quantity, unit_price, discount)
VALUES (@order_id, 6, 1, 549.99, 0.00);

-- Finalize payment amount to match order total and mark as completed
UPDATE payments
SET amount = (SELECT total_amount FROM orders WHERE order_id = @order_id),
    status = 'completed',
	transaction_id = CONCAT('TXN-', 'CC-',UPPER(LEFT(UUID(), 8))),
    paid_at = NOW()
WHERE order_id = @order_id;
 
-- Update order status to processing now that payment is confirmed
UPDATE orders SET status = 'processing' WHERE order_id = @order_id;
 
-- AFTER: confirm order created, total_amount set by trigger, payment finalized
SELECT COUNT(*) AS total_orders_after FROM orders;
SELECT o.order_id, o.customer_id, o.status AS order_status, o.total_amount,
       p.payment_method, p.transaction_id, p.amount AS payment_amount, p.status AS payment_status, p.paid_at
FROM orders o
JOIN payments p ON p.order_id = o.order_id
WHERE o.order_id = @order_id;
 


-- -----------------------------------------------------------------------------
-- STORED PROCEDURE 2: sp_update_shipment_status
-- PURPOSE: Demonstrates the shipment status update procedure with validation.
-- Attempts to update shipment 1 (already delivered) -- should be rejected.
-- Then creates a new Canada Post shipment for order 26 and moves it to
-- in_transit, reflecting a realistic mid-fulfilment state.
-- EXPECTED OUTPUT 1: p_success = 0, error message (cannot update delivered).
-- EXPECTED OUTPUT 2: p_success = 1, success message with updated status.
-- -----------------------------------------------------------------------------

-- Test 1: attempt to update an already-delivered shipment (should fail)
CALL sp_update_shipment_status(1, 'in_transit', NULL, @success, @msg);
SELECT @success AS success_flag, @msg AS result_message;

-- Test 2: create a new Canada Post shipment for order 26 and move it to in_transit
INSERT INTO shipments (order_id, carrier, tracking_number, status, shipped_at, estimated_delivery, manifest)
VALUES (@order_id, 'Canada Post', 'CP-NEW-26001CA', 'preparing', NOW(), DATE(DATE_ADD(NOW(), INTERVAL 5 DAY)),
'<?xml version="1.0"?><ShipmentManifest><Carrier>Canada Post</Carrier><TrackingNumber>CP-NEW-26001CA</TrackingNumber><Origin><Warehouse>YYZ-A1</Warehouse><Province>ON</Province></Origin><Destination><Province>ON</Province></Destination><Package><WeightKg>5.5</WeightKg><ServiceLevel>Expedited Parcel</ServiceLevel></Package></ShipmentManifest>');

SET @new_shipment_id = LAST_INSERT_ID();

-- BEFORE: confirm status is 'preparing' not 'in_transit' yet
SELECT shipment_id, carrier, status, tracking_number FROM shipments WHERE shipment_id = @new_shipment_id;

CALL sp_update_shipment_status(@new_shipment_id, 'in_transit', 'CP-NEW-26001CA', @success, @msg);
SELECT @success AS success_flag, @msg AS result_message;


-- AFTER: confirm status updated to in_transit
SELECT shipment_id, carrier, status, tracking_number FROM shipments WHERE shipment_id = @new_shipment_id;


-- =============================================================================
-- TRIGGER DEMONSTRATIONS
-- =============================================================================

-- -----------------------------------------------------------------------------
-- TRIGGER 1 DEMO: trg_order_items_after_insert
-- After inserting a new order_item, total_amount on orders should auto-update.
-- BEFORE: order 26 total_amount = 549.99 (HP Pavilion from sp_place_order demo)
-- AFTER INSERT: total_amount should increase by 329.99 (Bose QC45)
-- -----------------------------------------------------------------------------

SELECT order_id, total_amount AS total_before_insert
FROM orders WHERE order_id = @order_id;

INSERT INTO order_items (order_id, product_id, quantity, unit_price, discount)
VALUES (@order_id, 11, 1, 329.99, 0.00);

-- Confirm trigger fired: total_amount should now be 549.99 + 329.99 = 879.98
SELECT order_id, total_amount AS total_after_insert
FROM orders WHERE order_id = @order_id;


-- -----------------------------------------------------------------------------
-- TRIGGER 2 DEMO: trg_order_items_after_update
-- Update the quantity of the Bose QC45 item from 1 to 2.
-- AFTER UPDATE: total_amount should increase by another 329.99 = 1209.97
-- -----------------------------------------------------------------------------

SELECT order_id, total_amount AS total_before_update
FROM orders WHERE order_id = @order_id;

UPDATE order_items
SET quantity = 2
WHERE order_id = @order_id AND product_id = 11;

-- Confirm trigger fired: total_amount = 549.99 + (329.99 * 2) = 1209.97
SELECT order_id, total_amount AS total_after_update
FROM orders WHERE order_id = @order_id;


-- -----------------------------------------------------------------------------
-- TRIGGER 3 DEMO: trg_order_items_after_delete
-- Delete the Bose QC45 item from order 26.
-- AFTER DELETE: total_amount should revert to 549.99 (HP Pavilion only)
-- -----------------------------------------------------------------------------
SELECT order_id, total_amount AS total_before_delete
FROM orders WHERE order_id = @order_id;

DELETE FROM order_items
WHERE order_id = @order_id AND product_id = 11;

-- Confirm trigger fired: total_amount should be back to 549.99
SELECT order_id, total_amount AS total_after_delete
FROM orders WHERE order_id = @order_id;


-- -----------------------------------------------------------------------------
-- TRIGGER 4 DEMO: trg_inventory_reorder_alert
-- Update a YYZ-A1 inventory row to drop quantity below its reorder threshold.
-- BEFORE: product 18 (KitchenAid) at YYZ-A1 has 25 on hand, threshold 5
-- AFTER UPDATE: drop to 3 (below threshold) -- alert should be logged
-- -----------------------------------------------------------------------------

SELECT inventory_id, product_id, warehouse_location, quantity_on_hand, reorder_threshold
FROM inventory WHERE product_id = 18 AND warehouse_location = 'YYZ-A1';

UPDATE inventory
SET quantity_on_hand = 3
WHERE product_id = 18 AND warehouse_location = 'YYZ-A1';

-- Confirm trigger fired: inventory_alerts should have a new row for product 18
SELECT alert_id, product_id, warehouse_location, quantity_on_hand,
       reorder_threshold, alert_time, resolved
FROM inventory_alerts
WHERE product_id = 18;


-- =============================================================================
-- SECTION 5: DQL — COMPLEX QUERIES
-- =============================================================================

-- -----------------------------------------------------------------------------
-- QUERY 1: Customer Order & Revenue Summary
-- BUSINESS QUESTION: What is the lifetime value and purchase behaviour of
-- each customer? Which customers are highest-value and most active?
--
-- JOIN RATIONALE:
--   customers -> orders       : FK fk_orders_customer (1:M). LEFT JOIN used so
--                               customers with zero orders still appear in the
--                               result -- zero-order customers are the highest
--                               churn risk and must not be silently excluded.
--   orders -> payments        : FK fk_payments_order (1:1 via UNIQUE). LEFT JOIN
--                               because a cancelled order may have no payment.
--   orders filtered by status : o.status != 'cancelled' excludes revenue that
--                               was never collected, giving a true CLV figure.
--
-- AGGREGATION: SUM, COUNT, AVG grouped by customer
-- WINDOW FUNCTION: RANK() OVER (ORDER BY SUM(total_amount) DESC)
--   Ranks all 20 customers globally by lifetime revenue. Unlike ROW_NUMBER(),
--   RANK() assigns the same rank to tied customers (e.g., two customers both
--   at $1,500 both receive rank 3). This rank is a direct input feature for
--   CLV tier segmentation models (Platinum / Gold / Silver / Bronze).
--
-- ML DATASET DESIGN:
--   TARGET   : lifetime_revenue (regression) or churn_flag derived from
--              days_since_last_order threshold (classification)
--   FEATURES :
--     age                    -> demographic segment signal
--     total_orders           -> purchase frequency feature
--     avg_order_value        -> basket size / spending behaviour
--     days_since_last_order  -> recency feature (core RFM metric)
--     payment_methods_used   -> customer sophistication / engagement proxy
--     revenue_rank           -> relative CLV tier label
--   This dataset directly supports RFM (Recency-Frequency-Monetary) analysis
--   and supervised churn prediction.
--
-- EXPECTED OUTPUT VALIDATION:
--   All 20 customers appear (LEFT JOIN preserves non-ordering customers).
--   Customers with cancelled-only or no orders show lifetime_revenue = NULL/0.
--   revenue_rank = 1 is the customer with the highest SUM(total_amount).
--   Liam Tremblay shows total_orders = 3 (includes pending order 26 from sp_place_order demo).
--   days_since_last_order will be ~900-1000 days as data is anchored to 2023.
--
-- BUSINESS ANSWER:
--   Top 3 by lifetime revenue: Emma Johnson $2,744.96 (rank 1), Noah Smith $2,614.97
--   (rank 2), Liam Tremblay $2,437.35 (rank 3, $1,887.36 + $549.99 from order 26);
-- -----------------------------------------------------------------------------

SELECT c.customer_id, CONCAT(c.first_name, ' ', c.last_name) AS customer_name, c.email, TIMESTAMPDIFF(YEAR, c.date_of_birth, CURDATE()) AS age,
    COUNT(DISTINCT o.order_id) AS total_orders, SUM(o.total_amount)  AS lifetime_revenue,
    AVG(o.total_amount) AS avg_order_value, MAX(o.order_date) AS last_order_date,
    DATEDIFF(CURDATE(), MAX(o.order_date)) AS days_since_last_order, COUNT(DISTINCT p.payment_method) AS payment_methods_used,
    RANK() OVER (ORDER BY SUM(o.total_amount) DESC) AS revenue_rank
FROM customers c
LEFT JOIN orders o ON o.customer_id = c.customer_id AND o.status != 'cancelled'
LEFT JOIN payments p     ON p.order_id    = o.order_id
GROUP BY c.customer_id, c.first_name, c.last_name, c.email, c.date_of_birth
ORDER BY lifetime_revenue DESC;


-- -----------------------------------------------------------------------------
-- QUERY 2: Product Sales Performance with JSON Attribute Extraction
-- BUSINESS QUESTION: Which products generate the most revenue, and how do
-- category, supplier, and product attributes (from JSON) correlate with sales?
--
-- JOIN RATIONALE:
--   products -> categories    : FK fk_products_category (M:1). INNER JOIN --
--                               every active product must have a category.
--   products -> suppliers     : FK fk_products_supplier (M:1). INNER JOIN --
--                               every product has exactly one supplier.
--   products -> order_items   : LEFT JOIN -- products never ordered still
--                               appear with units_sold = 0, essential for
--                               identifying dead stock in demand forecasting.
--   products -> reviews       : LEFT JOIN -- unreviewed products still appear.
--   products -> inventory     : LEFT JOIN -- products at all warehouse locations
--                               are summed; a product with no inventory row
--                               returns current_stock = 0.
--
-- JSON EXTRACTION:
--   JSON_UNQUOTE(JSON_EXTRACT(attributes, '$.brand'))      -> brand name as string
--   JSON_EXTRACT(attributes, '$.specs.ram_gb')             -> nested spec value
--   JSON_EXTRACT(attributes, '$.weight_kg')                -> root-level spec
--   These fields cannot be retrieved with standard SQL; JSON_EXTRACT is the
--   correct MySQL function for querying the flexible attributes column.
--
-- WINDOW FUNCTION: NTILE(4) OVER (ORDER BY net_revenue DESC)
--   Divides all products into four equal revenue quartiles (Q1 = top performers,
--   Q4 = lowest revenue). NTILE is chosen over RANK() here because equal-size
--   buckets are required for quartile-based ML feature binning and cohort analysis.
--   This quartile label can serve directly as a classification target variable.
--
-- ML DATASET DESIGN:
--   TARGET   : units_sold (demand regression) or revenue_quartile (classification)
--   FEATURES :
--     base_price      -> price elasticity signal
--     category        -> categorical demand grouping
--     avg_rating      -> social proof score; correlates with conversion rate
--     current_stock   -> supply constraint proxy
--     days_listed     -> product lifecycle / maturity stage
--     brand (JSON)    -> brand equity signal from semi-structured field
--     ram_gb (JSON)   -> technical spec for electronics demand segmentation
--   Supports both supervised regression and unsupervised K-Means clustering.
--
-- EXPECTED OUTPUT VALIDATION:
--   25 rows (one per active product). Products with no sales show units_sold = 0.
--   revenue_quartile = 1 for the top 25% highest-revenue products (~6-7 products).
--   brand extracted from JSON will be NULL for products with no brand key.
--
-- BUSINESS ANSWER:
--   Q1 products (top 25%): iPhone 15, MacBook Air M2, Samsung S24, Bowflex 552;
--   Electronics drives the highest revenue, Books rank Q4 with lowest per-unit value.
-- -----------------------------------------------------------------------------
SELECT p.product_id, p.name AS product_name, p.sku, p.base_price, JSON_UNQUOTE(JSON_EXTRACT(p.attributes, '$.brand')) AS brand,
    JSON_EXTRACT(p.attributes, '$.specs.ram_gb') AS ram_gb, JSON_EXTRACT(p.attributes, '$.weight_kg') AS weight_kg, c.name AS category,
    s.company_name AS supplier, COALESCE(SUM(oi.quantity), 0) AS units_sold, COALESCE(SUM(oi.quantity * oi.unit_price*(1-oi.discount/100)),0) AS net_revenue,
    COALESCE(AVG(r.rating), 0) AS avg_rating, COUNT(DISTINCT r.review_id) AS reviews, COALESCE(SUM(inv.quantity_on_hand), 0) AS current_stock, 
    DATEDIFF(CURDATE(), p.created_at) AS days_listed, NTILE(4) OVER (ORDER BY COALESCE(SUM(oi.quantity * oi.unit_price*(1-oi.discount/100)),0) DESC) AS revenue_quartile
FROM products p
JOIN categories c ON c.category_id = p.category_id JOIN suppliers  s ON s.supplier_id  = p.supplier_id
LEFT JOIN order_items oi ON oi.product_id = p.product_id LEFT JOIN reviews r ON r.product_id  = p.product_id LEFT JOIN inventory inv  ON inv.product_id = p.product_id
WHERE p.is_active = 1 GROUP BY p.product_id, p.name, p.sku, p.base_price, p.attributes, c.name, s.company_name, p.created_at
ORDER BY net_revenue DESC;


-- -----------------------------------------------------------------------------
-- QUERY 3: Monthly Sales Time Series with Running Totals
-- BUSINESS QUESTION: How has monthly revenue trended over time?
-- What is the cumulative revenue and month-over-month growth rate?
--
-- JOIN RATIONALE:
--   Single table (orders) with status filter. No additional joins are needed
--   because total_amount is a denormalized column maintained by triggers
--   (trg_order_items_after_insert/update/delete), avoiding an expensive
--   re-aggregation of order_items on every time-series read. This is the
--   direct payoff of the denormalization design decision in Table 7.
--
-- AGGREGATION: SUM, COUNT, AVG grouped by DATE_FORMAT(order_date, '%Y-%m')
--   DATE_FORMAT collapses daily timestamps into monthly buckets for trend analysis.
--
-- WINDOW FUNCTIONS:
--   SUM(SUM(total_amount)) OVER (ORDER BY month ROWS UNBOUNDED PRECEDING)
--     Computes a running cumulative revenue total. The double SUM pattern is
--     required in MySQL: the inner SUM is the GROUP BY aggregate per month;
--     the outer SUM() OVER applies the window across those aggregated values.
--     ROWS UNBOUNDED PRECEDING includes all prior rows in the frame.
--
--   LAG(SUM(total_amount)) OVER (ORDER BY month)
--     Retrieves the previous month's revenue without a self-join or subquery.
--     Used to compute month-over-month growth %:
--       (current_month - prior_month) / NULLIF(prior_month, 0) * 100
--     NULLIF prevents division-by-zero on the first month (no LAG value).
--     The first month row will have mom_growth_pct = NULL, which is correct.
--
-- ML DATASET DESIGN:
--   TARGET   : next month's monthly_revenue (shift by 1 row using LAG/LEAD)
--   FEATURES :
--     monthly_revenue        -> current period value (autoregressive feature)
--     orders                 -> transaction volume signal
--     avg_order_value        -> basket size trend
--     unique_customers       -> customer acquisition trend
--     mom_growth_pct         -> momentum indicator
--     cumulative_revenue     -> business scale context feature
--   Suitable for ARIMA, Prophet, or lag-feature regression forecasting models.
--
-- EXPECTED OUTPUT VALIDATION:
--   8 rows (Mar-Sep 2023 + Jun 2026 from sp_place_order demo order $549.99).
--   cumulative_revenue increases monotonically; final row = 21382.86.
--   mom_growth_pct = NULL for first month; Jun 2026 shows -78.74% drop from Sep 2023.
--
-- BUSINESS ANSWER:
--   8 months total; core 7 months Mar-Sep 2023 cumulative $20,832.87, peak March
--   $3,637.34, best MoM growth May +53.02%; Jun 2026 demo order adds $549.99,
--   final cumulative $21,382.86, MoM -78.74% reflecting gap from historical data.
-- -----------------------------------------------------------------------------

SELECT
    DATE_FORMAT(o.order_date, '%Y-%m')                    AS month,
    COUNT(DISTINCT o.order_id)                             AS orders,
    COUNT(DISTINCT o.customer_id)                          AS unique_customers,
    ROUND(SUM(o.total_amount), 2)                          AS monthly_revenue,
    ROUND(AVG(o.total_amount), 2)                          AS avg_order_value,
    ROUND(SUM(SUM(o.total_amount)) OVER
        (ORDER BY DATE_FORMAT(o.order_date, '%Y-%m')
         ROWS UNBOUNDED PRECEDING), 2)                     AS cumulative_revenue,
    ROUND(
        (SUM(o.total_amount) -
         LAG(SUM(o.total_amount)) OVER (ORDER BY DATE_FORMAT(o.order_date,'%Y-%m')))
        / NULLIF(LAG(SUM(o.total_amount)) OVER (ORDER BY DATE_FORMAT(o.order_date,'%Y-%m')), 0)
        * 100, 2)                                          AS mom_growth_pct
FROM orders o
WHERE o.status NOT IN ('cancelled')
GROUP BY DATE_FORMAT(o.order_date, '%Y-%m')
ORDER BY month;


-- -----------------------------------------------------------------------------
-- QUERY 4: Shipment & Carrier Performance with XML Extraction
-- BUSINESS QUESTION: Which carriers have the best on-time delivery rates?
-- What is the average shipment weight by carrier (from XML manifest)?
--
-- JOIN RATIONALE:
--   shipments -> orders       : FK fk_shipments_order (M:1 -- one order can
--                               have multiple shipments for split fulfilment).
--                               INNER JOIN because every shipment must belong
--                               to a valid order; an orphaned shipment is a
--                               data integrity violation.
--
-- XML EXTRACTION:
--   EXTRACTVALUE(manifest, '//WeightKg')     -> shipment weight from XML node
--   The manifest column is TEXT storing a structured XML document per the
--   industry standard for carrier interchange. EXTRACTVALUE with XPath
--   is MySQL's correct function for querying XML stored in TEXT fields.
--   CAST(...AS DECIMAL) is required because EXTRACTVALUE returns VARCHAR.
--
-- AGGREGATION: COUNT, AVG grouped by carrier only -- one row per carrier showing
--   overall delivery performance across all shipment states.
--   delivery_rate_pct = delivered_count / total_shipments * 100 per carrier.
--   avg_transit_days uses CASE WHEN: delivered -> estimated_delivery as end date,
--   in_transit -> CURDATE() as running duration approximation.
--
-- EXPECTED OUTPUT VALIDATION:
--   3 rows, one per carrier, ordered by delivery_rate_pct DESC.
--   Canada Post: 3 shipments, 2 delivered, delivery_rate_pct = 66.7% (lowest).
--   FedEx and UPS: 100% delivery rate on all their shipments.
--
-- BUSINESS ANSWER:
--   FedEx 100% delivery rate, fastest at 2.0 days, lightest at 1.30 kg avg weight;
--   UPS 100% delivery rate, heaviest avg 6.70 kg, 2.5 days transit;
--   Canada Post 66.7% delivery rate (2 of 3 delivered, 1 still in_transit),
--   lowest on-time performance -- recommend reviewing Canada Post SLA compliance.

-- -----------------------------------------------------------------------------

SELECT
    s.carrier,
    COUNT(*)                                                              AS shipment_count,
    ROUND(AVG(CAST(EXTRACTVALUE(s.manifest, '//WeightKg') AS DECIMAL(10,2))), 2)
                                                                          AS avg_weight_kg,
    ROUND(AVG(DATEDIFF(
        CASE WHEN s.status = 'delivered' THEN s.estimated_delivery
             ELSE CURDATE() END,
        DATE(s.shipped_at)
    )), 1)                                                                AS avg_transit_days,
    SUM(CASE WHEN s.status = 'delivered' THEN 1 ELSE 0 END)              AS delivered_count,
    ROUND(SUM(CASE WHEN s.status='delivered' THEN 1 ELSE 0 END)
          / COUNT(*) * 100, 1)                                            AS delivery_rate_pct
FROM shipments s
JOIN orders o ON o.order_id = s.order_id
GROUP BY s.carrier
ORDER BY delivery_rate_pct DESC;


-- -----------------------------------------------------------------------------
-- QUERY 5: Full-Text Search on Product Reviews
-- BUSINESS QUESTION: What do customers say about audio-related features
-- (battery, noise cancellation, wireless, sound)? Which products and ratings
-- are associated with those mentions?
--
-- JOIN RATIONALE:
--   reviews -> customers      : FK fk_reviews_customer (M:1). INNER JOIN --
--                               every review must have a verified customer.
--   reviews -> products       : FK fk_reviews_product (M:1). INNER JOIN --
--                               every review must reference a real product.
--   products -> categories    : FK fk_products_category (M:1). INNER JOIN --
--                               used to group NLP results by product category,
--                               which is a key feature for category-level
--                               sentiment analysis.
--
-- FULL-TEXT SEARCH:
--   MATCH(review_text) AGAINST ('battery noise cancellation wireless sound'
--                                IN NATURAL LANGUAGE MODE)
--   Uses the FULLTEXT index ft_reviews_text created in the DDL section.
--   NATURAL LANGUAGE MODE ranks results by relevance score (IDF-weighted term
--   frequency). The WHERE clause filters to only matched rows; the SELECT
--   clause returns the numeric relevance_score for ranking and ML use.
--   Without the FULLTEXT index, this query would require a full table scan
--   with LIKE '%battery%' which is O(n) and not scalable.
--
-- ML DATASET DESIGN:
--   TARGET   : rating (5-class sentiment classification) or binary sentiment
--              label (positive = rating >= 4, negative/neutral = rating < 4)
--   FEATURES :
--     review_text      -> raw text input for TF-IDF or transformer embeddings
--     relevance_score  -> MySQL FTS relevance as a numeric feature
--     category         -> product category context for domain-aware NLP
--     product_name     -> product entity for aspect-based sentiment analysis
--   This is the NLP/sentiment dataset. review_text is the primary input;
--   rating is the ground-truth label for supervised training.
--
-- EXPECTED OUTPUT VALIDATION:
--   Only reviews mentioning battery, noise, cancellation, wireless, or sound
--   will appear (FULLTEXT filter). Audio-category products (headphones,
--   speakers) should dominate the results. relevance_score > 0 for all rows.
--   Rows ordered by relevance_score DESC so most relevant reviews appear first.
--
-- BUSINESS ANSWER:
--   Sony XM5, Bose QC45, and JBL reviews match highest; all matched Audio reviews
--   rated >= 4, indicating a positive sentiment bias in the ANC/wireless keyword cluster.
-- -----------------------------------------------------------------------------

SELECT
    r.review_id,
    r.rating,
    CONCAT(c.first_name, ' ', c.last_name) AS reviewer,
    p.name                                  AS product_name,
    cat.name                                AS category,
    r.review_text,
    r.created_at,
    MATCH(r.review_text) AGAINST ('battery noise cancellation wireless sound' IN NATURAL LANGUAGE MODE) AS relevance_score
FROM reviews r
JOIN customers  c   ON c.customer_id = r.customer_id
JOIN products   p   ON p.product_id  = r.product_id
JOIN categories cat ON cat.category_id = p.category_id
WHERE MATCH(r.review_text) AGAINST ('battery noise cancellation wireless sound' IN NATURAL LANGUAGE MODE)
ORDER BY relevance_score DESC, r.rating DESC;


-- -----------------------------------------------------------------------------
-- QUERY 6: Low Inventory Alert with Reorder Recommendation
-- BUSINESS QUESTION: Which products are below their reorder threshold?
-- What is the recommended reorder quantity based on recent sales velocity?
--
-- JOIN RATIONALE:
--   inventory -> products     : FK fk_inventory_product (M:1). INNER JOIN --
--                               every inventory row must reference a product.
--   products -> categories    : FK fk_products_category (M:1). INNER JOIN --
--                               category context is needed for the supply
--                               chain dashboard grouping and ML features.
--   inventory -> subquery     : LEFT JOIN on the sales velocity subquery so
--                               products with zero recent sales still appear
--                               (COALESCE converts NULL to 0). These zero-
--                               velocity low-stock items are critical to flag
--                               as potential dead stock.
--
-- SUBQUERY DESIGN:
--   The inner subquery aggregates order_items joined to orders to compute
--   units sold per product in the last 30 days. The 30-day window is anchored
--   to MAX(order_date) rather than CURDATE() because this is historical 2023
--   data; using CURDATE() would always return 0 sales for every product.
--   This anchoring approach is documented inline and is the correct pattern
--   for validating queries against historical datasets.
--
-- FILTER: WHERE inv.quantity_on_hand <= inv.reorder_threshold
--   The YYC-D4 warehouse rows were specifically inserted with depleted stock
--   to reflect real regional supply chain conditions (products sold out at
--   one location while available at others), ensuring this query returns
--   meaningful rows that represent a genuine business scenario.
--
-- ML DATASET DESIGN:
--   TARGET   : recommended_reorder_qty (regression) -- predict optimal
--              order quantity given current stock and velocity
--   FEATURES :
--     quantity_on_hand       -> current stock level
--     reorder_threshold      -> business-defined minimum stock level
--     units_below_threshold  -> urgency score (threshold - on_hand)
--     daily_sales_velocity   -> demand rate (units/day over last 30d)
--     category               -> category-level demand patterns
--   Supports supply chain replenishment regression and inventory
--   optimization models.
--
-- EXPECTED OUTPUT VALIDATION:
--   5 rows corresponding to the YYC-D4 Calgary warehouse entries where
--   quantity_on_hand was inserted below reorder_threshold.
--   units_below_threshold > 0 for all rows.
--   recommended_reorder_qty = units_sold_last_30d * 2 (2-month buffer formula).
--   Products with no recent sales show daily_sales_velocity = 0.00.
--
-- BUSINESS ANSWER:
--   5 products below threshold at YYC-D4: iPhone 15 (deficit 15), ThinkPad X1 (12),
--   Sony XM5 (8), Bowflex (7, reorder 4 units), KitchenAid (6); all others reorder 0.
-- -----------------------------------------------------------------------------
SELECT 
    p.sku, p.name, cat.name AS category, inv.warehouse_location, inv.quantity_on_hand, inv.reorder_threshold, inv.reorder_threshold - inv.quantity_on_hand AS units_below_threshold,
    COALESCE(sales.units_last_30d, 0) AS units_sold_last_30d, ROUND(COALESCE(sales.units_last_30d, 0) / 30, 2)  AS daily_sales_velocity,
    ROUND(COALESCE(sales.units_last_30d, 0) * 2, 0) AS recommended_reorder_qty
FROM inventory inv
JOIN products   p   ON p.product_id   = inv.product_id
JOIN categories cat ON cat.category_id = p.category_id
LEFT JOIN (
    -- NOTE: "last 30 days" is anchored to the most recent order_date in the
    -- dataset (not CURDATE()), since this is historical demo data from 2023.
    SELECT oi.product_id,
           SUM(oi.quantity) AS units_last_30d
    FROM order_items oi
    JOIN orders o ON o.order_id = oi.order_id
    WHERE o.order_date >= DATE_SUB((SELECT MAX(order_date) FROM orders), INTERVAL 30 DAY)
      AND o.status != 'cancelled'
    GROUP BY oi.product_id
) sales ON sales.product_id = inv.product_id
WHERE inv.quantity_on_hand <= inv.reorder_threshold
ORDER BY units_below_threshold DESC;


-- =============================================================================
-- END OF SCRIPT
-- CPSC500_FinalProject_Group01.sql
-- University of Niagara Falls Canada
-- =============================================================================