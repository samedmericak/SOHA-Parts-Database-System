-- ============================================================================
-- SOHA PARTS: ADVANCED ANALYTICS & CONCURRENCY QUERIES (03_business_queries.sql)
-- ============================================================================
USE soha_parts;

-- ----------------------------------------------------------------------------
-- QUERY 1 (CTE + JOIN + Steve Conger VIEW):
-- Müşteri Bazlı Toplam Ciro, KDV ve Sipariş Özeti
-- ----------------------------------------------------------------------------
WITH CustomerRevenue AS (
    SELECT 
        c.customer_id,
        c.company_name,
        COUNT(DISTINCT w.waybill_id) AS total_waybills,
        COALESCE(SUM(vt.subtotal), 0) AS net_revenue,
        COALESCE(SUM(vt.vat_total), 0) AS total_vat,
        COALESCE(SUM(vt.grand_total), 0) AS gross_revenue
    FROM Customers c
    LEFT JOIN Orders o ON c.customer_id = o.customer_id
    LEFT JOIN Waybills w ON o.order_id = w.order_id
    LEFT JOIN v_waybill_totals vt ON w.waybill_id = vt.waybill_id
    GROUP BY c.customer_id, c.company_name
)
SELECT * FROM CustomerRevenue
ORDER BY gross_revenue DESC;

-- ----------------------------------------------------------------------------
-- QUERY 2 (WINDOW FUNCTION - RANK & SUM OVER):
-- Kategori İçi Parça Fiyat Sıralaması ve Kümülatif Stok Değeri
-- ----------------------------------------------------------------------------
SELECT 
    p.category,
    p.part_number,
    p.part_name,
    p.unit_price,
    i.quantity AS current_stock,
    (p.unit_price * i.quantity) AS stock_value,
    RANK() OVER (PARTITION BY p.category ORDER BY p.unit_price DESC) AS price_rank_in_category,
    SUM(p.unit_price * i.quantity) OVER (PARTITION BY p.category) AS category_total_stock_value
FROM Parts p
JOIN Inventories i ON p.part_id = i.part_id;

-- ----------------------------------------------------------------------------
-- QUERY 3 (MULTI-TABLE JOIN - VIN Fitment & OEM Cross-Reference Lookup):
-- Şasi Numarasına (VIN) Göre Uyumlu Parçalar, Muadil OEM Kodları ve Canlı Stok
-- ----------------------------------------------------------------------------
SELECT 
    v.vin,
    CONCAT(v.make, ' ', v.model, ' (', v.engine_code, ')') AS vehicle_info,
    p.part_number,
    p.part_name,
    GROUP_CONCAT(DISTINCT CONCAT(ocr.brand_name, ': ', ocr.oem_number) SEPARATOR ' | ') AS oem_codes,
    i.warehouse_code,
    i.shelf_location,
    i.quantity AS available_stock,
    p.unit_price
FROM Vehicles v
JOIN Vehicle_Part_Compatibility vpc ON v.vehicle_id = vpc.vehicle_id
JOIN Parts p ON vpc.part_id = p.part_id
LEFT JOIN OEM_Cross_References ocr ON p.part_id = ocr.part_id
LEFT JOIN Inventories i ON p.part_id = i.part_id
WHERE v.vin = 'WVWZZZ1KZ8W123456'
GROUP BY v.vin, vehicle_info, p.part_number, p.part_name, i.warehouse_code, i.shelf_location, i.quantity, p.unit_price;

-- ----------------------------------------------------------------------------
-- QUERY 4 (WINDOW FUNCTION - LAG & Running Total):
-- Stok Hareketleri Denetim Günlüğü ve Kümülatif Stok Değişimi (BR-09 / BR-10)
-- ----------------------------------------------------------------------------
SELECT 
    sm.movement_id,
    p.part_number,
    p.part_name,
    sm.movement_type,
    sm.quantity_delta,
    sm.reason_code,
    w.waybill_no,
    sm.created_at,
    SUM(sm.quantity_delta) OVER (PARTITION BY sm.inventory_id ORDER BY sm.movement_id) AS running_net_delta
FROM Stock_Movements sm
JOIN Inventories i ON sm.inventory_id = i.inventory_id
JOIN Parts p ON i.part_id = p.part_id
LEFT JOIN Waybills w ON sm.waybill_id = w.waybill_id
ORDER BY sm.created_at DESC;

-- ----------------------------------------------------------------------------
-- QUERY 5 (CTE + HAVING - Düşük Stok ve Aktif Sepet Kilidi Risk Raporu):
-- Kritik Seviyedeki Parçalar ve Rezerve Edilmiş Miktarlar (BR-03 / BR-06)
-- ----------------------------------------------------------------------------
WITH ActiveLocks AS (
    SELECT inventory_id, SUM(reserved_qty) AS locked_qty
    FROM Stock_Reservations
    WHERE status = 'ACTIVE' AND expires_at > NOW()
    GROUP BY inventory_id
)
SELECT 
    p.part_number,
    p.part_name,
    i.warehouse_code,
    i.quantity AS physical_qty,
    COALESCE(al.locked_qty, 0) AS reserved_qty,
    (i.quantity - COALESCE(al.locked_qty, 0)) AS net_sellable_qty
FROM Inventories i
JOIN Parts p ON i.part_id = p.part_id
LEFT JOIN ActiveLocks al ON i.inventory_id = al.inventory_id
HAVING net_sellable_qty <= 10
ORDER BY net_sellable_qty ASC;

-- ----------------------------------------------------------------------------
-- QUERY 6 (CONCURRENCY / RACE CONDITION PREVENTION - InnoDB FOR UPDATE):
-- Son Kalan Ürünün Eşzamanlı Satın Alınmasında Eksi Stoğu Önleyen İşlem Kilidi
-- ----------------------------------------------------------------------------
START TRANSACTION;

-- 1. İlgili stok satırını kilitle (Diğer oturumlar COMMIT/ROLLBACK'e kadar bekler)
SELECT inventory_id, quantity 
FROM Inventories 
WHERE part_id = 6 AND warehouse_code = 'IST-ANA' 
FOR UPDATE;

-- 2. Stok yeterliyse düş ve hareket kaydı oluştur (Uygulama katmanında IF quantity >= req_qty kontrolü ile)
UPDATE Inventories 
SET quantity = quantity - 1 
WHERE part_id = 6 AND warehouse_code = 'IST-ANA' AND quantity >= 1;

INSERT INTO Stock_Movements (inventory_id, waybill_id, movement_type, quantity_delta, reason_code)
VALUES (6, NULL, 'OUT', -1, 'CONCURRENCY_SAFE_SALE');

COMMIT;